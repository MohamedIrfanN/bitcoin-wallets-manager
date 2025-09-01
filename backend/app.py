from fastapi import FastAPI, Query, UploadFile, File, Form
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field
from services import svc_wallet, svc_mult_sig_wallet
from fastapi import FastAPI, HTTPException
from typing import Optional, List, Dict, Any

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


#############################

class MultiSigCreateIn(BaseModel):
    """Request body for creating or opening a multisig wallet."""
    name: str
    m_required: int
    cosigner_xpubs: List[str]
    my_mnemonic: Optional[str] = None  # optional; if provided backend may derive caller's xpub


class MsCreateAndSaveTxOut(BaseModel):
    txid: str
    rawtx: str
    saved_to: str
    

class MsWalletInfoOut(BaseModel):
    wallet: str
    network: str
    m_required: Optional[int]
    n_total: Optional[int] 
    master_address: str
    private_wif: str
    cosigners_pub: List[str]



class MsParseIn(BaseModel):
    rawtx_hex: str 

class MsParseOut(BaseModel):
    verified: bool

class MsSignIn(BaseModel):
    path: str
    mnemonic: str

class MsSignOut(BaseModel):
    verified: bool
    saved: bool
    info: Dict[str,Any]
    signs: int
    signs_needed: int

class MsCheckIn(BaseModel):
    path: str

class MsCheckOut(BaseModel):
    verified: bool
    info: Dict[str, Any]  
    signs: int
    signs_needed: int  

class MsBroadcastIn(BaseModel):
    path: str

class MsBroadcastOut(BaseModel):
    txid: str

#############################################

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
    


#######################

@app.post("/api/ms/wallets")
def api_create_multisig_wallet(body: MultiSigCreateIn):
    """
    Create or open a multisig wallet.
    Body fields:
      - name: wallet name
      - m_required: signatures required (m)
      - cosigner_xpubs: list of XPUBs for the other cosigners
      - my_mnemonic: optional; if provided, backend may derive the caller's xpub
    Returns: {"wallet": str, "network": str, "existed": bool}
    """
    try:
        # Expecting svc to return (wallet_obj, existed_flag)
        print(body.name)
        print(body.m_required)
        print(body.cosigner_xpubs)
        print(body.my_mnemonic)
        w, mnemonic, existed = svc_mult_sig_wallet.create_or_open_multisig_wallet(
            name=body.name,
            sigs_required=body.m_required,
            cosigner_xpubs=body.cosigner_xpubs,
            my_secret_mnemonic=body.my_mnemonic,
        )
        return {
            "name": w.name,
            "network": w.network.name,
            "address": w.get_key(0).address,
            "private_key":w.wif(is_private=True),
            "mnemonic": mnemonic if mnemonic else "",
            "exists": existed 
        }
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))
    


@app.get("/api/ms/wallets/{name}/info", response_model=MsWalletInfoOut)
def api_get_multisig_wallet_info(name: str):
    try:
        info = svc_mult_sig_wallet.get_multisig_wallet_info(name)
        return info
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))

    

@app.post("/api/ms/tx/create-save", response_model=MsCreateAndSaveTxOut)
def api_ms_create_and_save_tx(body: CreateTxIn):
    try:
        created = svc_mult_sig_wallet.create_and_save_tx(
            wallet_name=body.wallet_name,
            to_address=body.to_address,
            amount=body.amount,
        )
        return {"txid": created['txid'], "rawtx": created['rawtx'],"saved_to": created['path']}
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))
    


@app.post("/api/ms/tx/check", response_model=MsCheckOut)
def api_ms_check_tx(body: MsCheckIn):
    """
    Loads a tx from a file and checks if it's fully signed/verified.
    """
    try:
        res = svc_mult_sig_wallet.ms_verify_tx(body.path)
        return {
            "verified": res['verified'], 
            "info": res['info'],
            "signs": res["signs"],
            "signs_needed": res["signs_needed"]
            }

    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Check failed: {e}")
    



@app.post("/api/ms/tx/sign", response_model=MsSignOut)
def api_ms_sign_tx(body: MsSignIn):
    """
    Signs the provided raw tx hex with any keys available in the local multisig wallet.
    (Does NOT broadcast.)
    """
    try:
        res = svc_mult_sig_wallet.ms_sign_tx_hex(body.path, body.mnemonic)
        return {
            "verified": bool(res["verified"]),
            "saved": bool(res["saved"]),
            "info": res["info"],
            "signs": res["signs"],
            "signs_needed": res["signs_needed"]
        }
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))

@app.post("/api/ms/tx/broadcast", response_model=MsBroadcastOut)
def api_ms_broadcast_tx(body: MsBroadcastIn):
    """
    Broadcasts a raw transaction hex. You should call /sign first and only
    enable the UI broadcast button if /verify says true.
    """
    try:
        res = svc_mult_sig_wallet.ms_broadcast_rawtx(body.path)
        return {"txid": res["txid"]}
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))
