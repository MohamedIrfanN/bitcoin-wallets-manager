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
        my_secret_mnemonic: str, 
        cosigner_pubs: list[str],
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


    keys = [HDKey.from_passphrase(mnemonic,network=NETWORK,multisig=True)], 
    for pub in cosigner_pubs:
        keys.append(HDKey(pub, network=NETWORK, multisig=True, key_type='single'))

    print(f"✅ Creating new 2-of-2 multisig wallet '{name}' (P2WSH)...")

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
