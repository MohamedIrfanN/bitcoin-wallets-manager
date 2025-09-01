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

NETWORK = 'testnet' #Replace with 'bitcoin' for mainnet
WITNESS = "segwit"
DUST_THRESHOLD = 294 # Replace with your actual passphrase

srv = Service()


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
    
    
def create_or_open_wallet(
        name: str, 
        my_secret_mnemonic: str | None, 
        ) -> Wallet:
    """
    Create a new 3-of-5 multisig wallet or open it if it already exists.
    """
    print("hello");
    existing = open_if_wallet_exists(name)
    if existing:
        return existing, "", True
    #key_type='single'
    if my_secret_mnemonic:
        mnemonic = my_secret_mnemonic
    else:
        mnemonic = genearate_mnemonic()
    key = HDKey.from_passphrase(mnemonic,network=NETWORK)

    w = Wallet.create(
        name=name,
        keys=key,
        network=NETWORK,
        witness_type=WITNESS,
    )
    print(f"✅ Wallet '{name}' created\n")
    return w, mnemonic, False

def list_wallets() -> List[Dict[str, Any]]:
    """
    Return summaries of all wallets in the bitcoinlib database.
    """
    results = []
    for w in wallets_list():  # <- built-in bitcoinlib function
        try:
            wallet = Wallet(w['name'])
            results.append({
                "id": wallet.name,
                "network": wallet.network.name,
                "multiSig": wallet.multisig
            })
        except Exception as e:
            results.append({"id": w['name'], "error": str(e)})
    return results


def delete_wallet(name: str) -> bool:
    """
    Delete a wallet from bitcoinlib's database by name.
    Returns True on success, False on failure.
    """
    try:
        wallet_delete(name)
        return True
    except Exception as e:
        print("[Delete Error]", e)
        return False


def get_wallet_transactions(name: str, limit: int = 5) -> List[Dict[str, Any]]:
    """
    Return up to `limit` transactions for the given wallet.
    Each tx includes txid, date, amount, confirmations.
    """
    w = Wallet(name)
    # w.transactions_update()
    w.scan()
    txs = w.transactions()  # returns list of Transaction objects
    results = []
    print(txs)
    for t in txs[:limit]:
        results.append({
            "txid": t.txid,
            "date": str(getattr(t, "date", None)),
            "amount": getattr(t, "amount", None),
            "confirmations": getattr(t, "confirmations", None),
        })
    return results

def get_wallet_balance(name: str) -> dict:
    """
    Get balance for a wallet by name.
    Returns sats and network.
    """
    try:
        w = Wallet(name)
        w.utxos_update()
        w.transactions_update()
        # w.scan()
        balance_sats = w.balance()
        # print("-------------------")
        # print(balance_sats)
        return {
            "wallet": name,
            "balance_sats": balance_sats,
            "network": w.network.name if hasattr(w, "network") else NETWORK,
        }
    except Exception as e:
        raise RuntimeError(f"Failed to get balance: {e}")
    

def get_wallet_receive_address(name: str, fresh: bool = False) -> dict:
    """
    Get a receive address for the given wallet.
    Works for both single-sig and multisig.
    If fresh=True, derive the next external address (index advances).
    """
    w = Wallet(name)
    try:
        if not fresh:
            key = w.get_key(change=0)
            return {"wallet": name, "address": key.address}

        # fresh = True
        if getattr(w, "multisig", False):
            # Prefer explicitly moving to next index when possible
            keys = list(w.keys(change=0))
            last_idx = -1
            for k in keys:
                idx = getattr(k, "key_index", getattr(k, "index", None))
                if isinstance(idx, int):
                    last_idx = max(last_idx, idx)
                elif isinstance(idx, str) and idx.isdigit():
                    last_idx = max(last_idx, int(idx))
            next_idx = last_idx + 1

            # Try API that supports key_index on get_key
            try:
                key = w.get_key(change=0, key_index=next_idx)  # some versions support this
            except TypeError:
                # Fallback: rely on new_key auto-advance (no key_index arg supported)
                key = w.new_key(change=0)
        else:
            # single-sig → new_key will advance index
            key = w.new_key(change=0)

        return {"wallet": name, "address": key.address}
    except Exception as e:
        raise RuntimeError(f"Failed to derive receive address: {e}")


def get_wallet_utxos(name: str, limit: int = 25) -> List[Dict[str, Any]]:
    """
    Return up to `limit` UTXOs for the given wallet.
    """
    w = Wallet(name)
    utxos = w.utxos()   # list of UTXO objects

    results = []
    for u in utxos[:limit]:
        results.append({
            "txid": u['txid'],
            "output_n": u['output_n'],       # output index
            "value": int(u['value']), # satoshis
            "address": u['address'],
            "confirmations": u['confirmations'],
        })
    return results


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
    

def create_and_broadcast_send_to(
    wallet_name: str,
    to_address: str,
    amount: int,              # sats
    message: str = "",        # optional note/description
) -> Dict[str, Any]:
    
    w = Wallet(wallet_name)

    # (Optional) Refresh local UTXOs/balance; ignore failures
    try:
        w.utxos_update()
    except Exception:
        pass
    # Build, sign, and BROADCAST in one call
    tx = w.send_to(
        to_address=to_address,
        amount=amount,
        broadcast=False if message else True,
        network=NETWORK 
    )
    if message:
        payload_1 = message.encode('utf-8')[0:80] # Limit to 80 bytes
        lock_script_1 = b'\x6a' + varstr(payload_1)  
        tx.outputs.append(Output(lock_script=lock_script_1, value=0,network=NETWORK)) 
        tx.sign(replace_signatures=True)
        print("--------")
        tx.send(True)
        print("---------")


    return {"txid": tx.txid, "rawtx": tx.as_hex()}



def is_valid_address_for_network(address: str) -> bool:
    """
    Validate that `address` is syntactically valid AND belongs to the configured NETWORK.
    Returns True/False only (no exception).
    """
    try:
        net = check_network_and_key(address)  # raises BKeyError if malformed/unknown
        # `net` can be a network object or a string name; normalize to a lowercase name
        if isinstance(net, str):
            name = net.lower()
        else:
            name = getattr(net, "name", "") .lower()
                # Accept common aliases
        if NETWORK.lower() in ("bitcoin", "mainnet"):
            return name in ("bitcoin", "mainnet")
        if NETWORK.lower() == "testnet":
            return "testnet" in name  # covers "testnet", "testnet3", etc.

        # Fallback: strict equality
        return name == NETWORK.lower()
    except BKeyError:
        return False
    except Exception:
        # Any unexpected error -> treat as invalid
        return False
    

def get_receive_address_history(name: str, limit: int = 20) -> dict:
    """
    Return the receive address history for a wallet.
    Returns a dict with 'addresses' key containing a list of dicts with 'index' and 'address'.
    """
    w = Wallet(name)
    try:
        keys = list(w.keys(change=0))  # external (receive) keys
        out: List[Dict[str, Any]] = []
        for k in keys[-limit:]:
            idx = getattr(k, "key_index", getattr(k, "index", None))
            out.append({
                "index": int(idx) if isinstance(idx, (int,)) or (isinstance(idx, str) and idx.isdigit()) else None,
                "address": str(getattr(k, "address", "")),
            })

        return out
    except Exception as e:
        raise RuntimeError(f"Failed to get receive address history: {e}")
    

def get_wallet_info(name: str) -> dict:
    """
    Return wallet name, network, master address, and private key (WIF).
    """
    try:
        w = Wallet(name)
        key = w.get_key()  # default (master) key
        return {
            "wallet": w.name,
            "network": w.network.name,
            "master_address": key.address,
            "private_wif": key.wif,   # private key in WIF
        }
    except Exception as e:
        raise RuntimeError(f"Failed to get wallet info: {e}")



    

