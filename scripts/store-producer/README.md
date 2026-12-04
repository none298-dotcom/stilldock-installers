# Windows Store producer companion: review-only contract

This separate draft adds a read-only stage preflight for the exact-file signer draft. There are no enabled plans. Only manual dispatch from the installer repository main ref is eligible. It cannot run from a PR or push, have production OIDC, invoke the signer, decrypt an artifact, upload binaries, or write the Store.

The four stage contracts are Inner, CheckoutHost, Outer and Verify. Before a later producer is allowed to obtain inputs, a reviewed plan must identify the exact app source and producer code commits, and every predecessor's exact successful main-ref run, workflow ID, executable archive identity and ciphertext hashes. Fixed names prevent arbitrary executable or artifact selection. A local output inventory can calculate PE hashes but always returns `approved:false`. Tests use only generated fixture bytes.

Stage assembly, private producer entrypoint integration, encryption/upload and final signed Windows verification are deliberately not activated here. Independent unsigned Windows QA proved the image/WiX and local component process; it did not provide a signable artifact. There is no release-ready producer in this draft. The release owner must review both drafts and the exact binary handoff separately before any activation. Main-ref identity is not a change to governance or branch protections.

Run local tests: `python3 scripts/store-producer/test_contract.py`.
