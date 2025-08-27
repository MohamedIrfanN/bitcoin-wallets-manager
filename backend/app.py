from fastapi import FastAPI, Query
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field
from services import svc_wallet
from fastapi import FastAPI, HTTPException
from typing import Optional, List

app = FastAPI()

app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:3000", "http://127.0.0.1:3000", "*"],
    allow_credentials=True, allow_methods=["*"], allow_headers=["*"]
)

class WalletIn(BaseModel):
    name: str
    mnemonic: Optional[str] = None

class TransactionOut(BaseModel):
    txid: str
    date: Optional[str] = None
    amount: Optional[int] = None
    confirmations: Optional[int] = None

class UtxoOut(BaseModel):
    txid: Optional[str] = None
    output_n: Optional[int] = None
    value: int
    address: Optional[str] = None
    confirmations: Optional[int] = None

class DeleteWalletOut(BaseModel):
    ok: bool


class BalanceResponse(BaseModel):
    wallet: str
    balance_sats: int
    network: str

class ReceiveAddressResponse(BaseModel):
    wallet: str
    address: str


class CreateTxIn(BaseModel):
    wallet_name: str
    to_address: str
    amount: int
    message: Optional[str] = None

class CreateTxOut(BaseModel):
    txid: str
    rawtx: str

class BroadcastIn(BaseModel):
    hex: str 


class BroadcastOut(BaseModel):
    txid: str



@app.post("/api/create_wallet")
def create_wallet(body: WalletIn):
    """Create or open a wallet by name + mnemonic"""
    w ,mnemonic, exists= svc_wallet.create_or_open_wallet(body.name,body.mnemonic)
    return {
        "name": w.name,
        "network": w.network.name,
        "address": w.get_key(0).address,
        "private_key":w.wif(is_private=True),
        "mnemonic": mnemonic if mnemonic else "",
        "exists": exists 
    }




@app.get("/api/wallets")
def list_wallets():
    try:
        return svc_wallet.list_wallets()
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
    

@app.delete("/api/wallets/{name}", response_model=DeleteWalletOut)
def api_delete_wallet(name: str):
    ok = svc_wallet.delete_wallet(name)
    if not ok:
        raise HTTPException(status_code=400, detail="Delete failed")
    return {"ok": True}
    



@app.get("/api/wallets/{name}/transactions", response_model=List[TransactionOut])
def get_wallet_transactions(name: str, limit: int = 5):
    """
    Fetch last N transactions for a wallet.
    """
    try:
        return svc_wallet.get_wallet_transactions(name, limit)
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))
    


@app.get("/api/wallets/{name}/utxos", response_model=List[UtxoOut])
def api_get_wallet_utxos(name: str, limit: int = 25):
    """
    Fetch UTXOs for a wallet.
    Example: /api/wallets/demo1/utxos?limit=5
    """
    try:
        return svc_wallet.get_wallet_utxos(name, limit)
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))
    

@app.get("/api/wallets/{name}/balance",response_model=BalanceResponse)
async def api_get_balance(name: str):
    try:
        return svc_wallet.get_wallet_balance(name)
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))
    

@app.post("/api/tx/create", response_model=CreateTxOut)
def api_create_tx(body: CreateTxIn):
    try:
        return svc_wallet.create_transaction(
            wallet_name=body.wallet_name,
            to_address=body.to_address,
            amount=body.amount,
            message=body.message or "",
        )
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))
    


@app.post("/api/tx/broadcast", response_model = BroadcastOut)
def api_broadcast_tx(body: BroadcastIn):
    """
    Broadcast a raw transaction hex and return only the txid.
    """
    if not body.hex or not isinstance(body.hex, str):
        raise HTTPException(status_code=400, detail="hex field (raw tx hex string) is required")
    txid = svc_wallet.broadcast_tx(body.hex)
    if not txid:
        raise HTTPException(status_code=400, detail="Broadcast failed")
    return {"txid": txid}





@app.get("/api/wallets/{name}/receive", response_model=ReceiveAddressResponse)
def api_get_wallet_receive_address(name: str, fresh: bool = Query(False)):
    return svc_wallet.get_wallet_receive_address(name, fresh=fresh)


@app.get("/api/wallets/{name}/receive/history")
def api_receive_address_history(name: str, limit: int = 20):
    """
    Return up to `limit` past receive addresses (external chain, change=0).
    Example: /api/wallets/demo1/receive/history?limit=25
    """
    try:
        return svc_wallet.get_receive_address_history(name, limit=limit)
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))



@app.post("/api/tx/create_and_broadcast", response_model=BroadcastOut)
def api_create_and_broadcast_tx(body: CreateTxIn):
    try:
        created = svc_wallet.create_and_broadcast_send_to(
            wallet_name=body.wallet_name,
            to_address=body.to_address,
            amount=body.amount,
            message=body.message or "",
        )
        return {"txid": created['txid']}
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))
    

@app.get("/api/validate_address")
def api_validate_address(address: str = Query(..., min_length=8, max_length=120)):
    """
    Validate a recipient address against the configured NETWORK.
    Returns: {"valid": bool, "network": "..."}
    """
    valid = svc_wallet.is_valid_address_for_network(address)
    return {"valid": valid, "network": "testnet"}


@app.get("/api/wallets/{name}/info")
def api_wallet_info(name: str):
    try:
        return svc_wallet.get_wallet_info(name)
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))