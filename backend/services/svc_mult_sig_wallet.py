from bitcoinlib.wallets import Wallet, wallet_create_or_open, WalletError
from bitcoinlib.mnemonic import Mnemonic
from bitcoinlib.transactions import Transaction, Output
from bitcoinlib.keys import HDKey
from bitcoinlib.wallets import wallets_list, wallet_delete
from typing import List, Dict, Any
from bitcoinlib.services.services import Service
import requests
from bitcoinlib.encoding import to_bytes, varstr
from bitcoinlib.keys import check_network_and_key, BKeyError
import base64
import pickle

NETWORK = 'testnet' #Replace with 'bitcoin' for mainnet
WITNESS = "segwit"
DUST_THRESHOLD = 294 # Replace with your actual passphrase


def genearate_mnemonic() -> str:
    """
    Generate a mnemonic phrase and display it to the user.
    """
    mnemonic = Mnemonic().generate()
    print("\n=== Your mnemonic (SAVE THIS SECURELY — do NOT share) ===")
    print(mnemonic)
    print("=========================================================\n")
    return mnemonic

def open_if_wallet_exists(name: str) -> Wallet | None:
    """"
    Open an existing wallet by name. Returns None if not found.
    """
    try:
        wallet = Wallet(name)
        print(f"⚠️ Wallet '{name}' already exists. Opening it.")
        return wallet
    except WalletError:
        return None
    


def create_or_open_multisig_wallet(
        name: str, 
        my_secret_mnemonic: str | None, 
        cosigner_xpubs: List[str],
        sigs_required: int
        ) -> Wallet:
    """
    Create a new 2-of-2 multisig wallet or open it if it already exists.
    """
    existing = open_if_wallet_exists(name)
    if existing:
        return existing, "", True

    if my_secret_mnemonic:
        mnemonic = my_secret_mnemonic
    else:
        mnemonic = genearate_mnemonic()


    keys = [mnemonic]
    
    for pub in cosigner_xpubs:
        keys.append(HDKey(pub, network=NETWORK, multisig=True, key_type='single'))

    # print(f"✅ Creating new 2-of-2 multisig wallet '{name}' (P2WSH)...")
    
    
    w = Wallet.create(
        name=name,
        keys=keys,
        network=NETWORK,
        witness_type=WITNESS,
        multisig=True,
        sigs_required=sigs_required
    )
    print(f"✅ Wallet '{name}' created\n")
    return w, mnemonic, False


# def get_multisig_wallet_info(name: str) -> dict:
    """
    Return wallet name, network, master address, and private key (WIF).
    """
    try:
        w = Wallet(name)
        key = w.get_key()  # default (master) key
        cosigners_pub: List[str] = []
        for cw in (w.cosigner or []):
            mk = getattr(cw, 'main_key', None)  # WalletKey
            if mk:
                hd = mk.key()  # -> HDKey
                # Prefer a true public-master string if available
                try:
                    cosigners_pub.append(hd.public_master().wif())
                except Exception:
                    # Fallback to a generic public WIF if public_master() isn't available for some key types
                    cosigners_pub.append(hd.wif(is_private=False))
        return {
            "wallet": w.name,
            "network": w.network.name,
            "sign_required": w.multisig_n_required,
            "cosigners_pub": cosigners_pub,
            "master_address": key.address,
            "private_wif": key.wif,   # private key in WIF
        }
    except Exception as e:
        raise RuntimeError(f"Failed to get wallet info: {e}")
    
def get_multisig_wallet_info(name: str) -> Dict[str, Any]:
    """
    Returns:
      {
        "wallet": str,
        "network": str,
        "m_required": int,
        "n_total": int,
        "master_address": str,
        "private_wif": str | "",
        "cosigners_pub": [xpub, ...]
      }
    """
    try:
        w = Wallet(name)
        w.info()
        # m-of-n
        m_required = getattr(w, "multisig_n_required", None)
        n_total   = getattr(w, "multisig_n_total", None)

        # master/first external address
        master_key = w.get_key()   # external chain
        master_address = getattr(master_key.address, "address", str(master_key.address))
    

        
        cosigners_pub: List[str] = []
        for cs in w.cosigner:
            if not cs.main_key.is_private:
                cosigners_pub.append(cs.wif(is_private=False))
            else:
                private_wif = cs.wif(is_private=True)

        

        return {
            "wallet": w.name,
            "network": w.network.name if hasattr(w, "network") else "unknown",
            "m_required": int(m_required) if m_required is not None else None,
            "n_total": int(n_total) if n_total is not None else None,
            "master_address": master_address,
            "private_wif": private_wif,
            "cosigners_pub": cosigners_pub,
        }
    except Exception as e:
        raise RuntimeError(f"Failed to get wallet info: {e}")

def create_and_save_tx(
    wallet_name: str,
    to_address: str,
    amount: int,              # sats
) -> Dict[str, Any]:
    
    w = Wallet(wallet_name)

    # (Optional) Refresh local UTXOs/balance; ignore failures
    # try:
    #     w.utxos_update()
    #     w.transactions_update()
    # except Exception:
    #     pass
    print(w.info())
    tx = w.send_to(to_address=to_address, amount=amount, network=NETWORK, broadcast=False)
    tx.info()
    tx.sign(HDKey.from_passphrase(passphrase="viable jewel brief pilot salute hero poem impose cactus unable debris fan"))
    print("======= Tx info After Signer Signature ========")
    tx.info()
    path = '/Users/irfan/Desktop/transaction10.tx'
    tx.save(path)


    return {"txid": tx.txid, "rawtx": tx.as_hex(), "path": path}







# def parse_tx_from_hex(rawtx_hex: str) -> Transaction:
#     """
#     Build a bitcoinlib Transaction from a raw hex string.
#     """
#     rawtx_hex = (rawtx_hex or '').strip()
#     if not rawtx_hex:
#         raise ValueError("Empty raw transaction hex")
#     # Two common constructors across versions; try both:
#     try:
#         tx = Transaction(rawtx=bytes.fromhex(rawtx_hex),network=NETWORK)
#         print(tx.info())
#     except TypeError:
#         raise RuntimeError("Hex to Transaction file failed")
#     return tx

def ms_sign_tx_hex(path: str, mnemonic: str) -> Dict[str, Any]:
    """
    Load a raw tx from hex, sign with the wallet's available keys, and report verification.
    Returns: { "signed_hex": str, "verified": bool, "inputs_signed": int }
    """
    try:
        with open(path, 'rb') as f:
            tx = pickle.load(f)
        print("Loaded tx")
        tx.info()
        tx.sign(HDKey.from_passphrase(passphrase=mnemonic, multisig=True, network=NETWORK, key_type='single'))
        tx.save('/Users/irfan/Desktop/transaction10.tx')
        checkVerify = ms_verify_tx(path=path)
        print(checkVerify)
        verified = checkVerify['verified']
        info = checkVerify['info']
        signs = checkVerify['signs']
        signs_needed = checkVerify['signs_needed']
        
    except:
        raise RuntimeError("Signing Failed")
    return {
        "verified": verified,
        "saved": True,
        "info": info,
        "signs": signs,
        "signs_needed": signs_needed
        }

def ms_broadcast_rawtx(path: str) -> Dict[str, Any]:
    """
    Broadcast a raw transaction hex. Returns {"txid": "..."}.
    """
    try:
        with open(path, "rb") as f:
            tx = pickle.load(f)
        txid = broadcast_tx(tx.as_hex())
        return {"txid": txid}
    except Exception as e:
        raise RuntimeError(f"Broadcast failed: {e}")
    

def broadcast_tx(rawtx: str) -> str | None:
    """
    Broadcast raw transaction via mempool.space.
    Returns txid on success, else None.
    """
    url = "https://mempool.space/testnet/api/tx"
    headers = {"Content-Type": "text/plain"}
    try:
        r = requests.post(url, data=rawtx, headers=headers, timeout=20)
        if r.status_code != 200:
            # mempool returns error text in body; keep it visible in logs
            print("[Broadcast Error]", r.status_code, r.text)
        r.raise_for_status()
        return r.text.strip()  # txid
    except requests.exceptions.HTTPError as e:
        print(f"[Broadcast Error] {e}")
        if hasattr(e, "response") and e.response is not None:
            print("Response body:", e.response.text)
        return None
    except requests.exceptions.RequestException as e:
        print(f"[Request Failed] {e}")
        return None
    except Exception as e:
        print(f"[Unexpected Error] {e}")
        return None   

def ms_verify_tx(path: str) -> Dict[str, Any]:
    """
    Verify a raw tx without signing/broadcasting. Returns {"verified": bool}.
    """
    with open(path, "rb") as f:
            tx = pickle.load(f)
    
        # Gather transaction info (convert to dict if needed)
    info = tx.as_dict()

    # try:
    #     info = tx.as_dict()
    # except Exception:
    #     try:
    #         info = tx.info(as_string=False)  # if your tx.info() returns dict
    #     except Exception:
    #         info = {"summary": str(tx)}
    signs = len(tx.inputs[0].signatures)
    signs_needed = tx.inputs[0].sigs_required - signs
    verified = info['verified']

    return {
        "verified": verified, 
        "info": info,
        "signs": signs,
        "signs_needed": signs_needed
        }
