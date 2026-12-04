# Windows Store exact-file signing proposal

This is a review-only signing stage. The normal Windows signer is unchanged. This workflow has no pull-request or push trigger; its signing job is restricted to a manual dispatch from this repository's main ref. No stage plan is included, so dispatching this workflow by itself cannot sign anything.

A separate reviewed preparation change is still required: assemble the Store-only app, produce the exact staged inner files, reintegrate and check signed native libraries and the managed checkout DLL, bundle and sign the checkout host, then assemble and sign the outer installer. Each job needs a reviewed stage plan pinning the source and Windows build provenance, the exact SHA-256 digests, and a successful main-ref producer run. The producer, installed notices check, and final full native trust and offline smoke gates are not included in this PR. Do not create stage plans or dispatch against a package until those gates are ready and release approval is recorded.

Inputs and outputs at this boundary are encrypted artifacts; the only handoff output is ciphertext. Each source and destination stage has a fixed filename allowlist. Native Authenticode must report a valid timestamped signature from the expected publisher before cryptographic outputs leave the signing runner.

Run offline preflight: `python3 scripts/store-signing/test_preflight.py`. It uses synthetic text, fresh throwaway GPG material, and PowerShell. It does not invoke Azure or sign anything.
