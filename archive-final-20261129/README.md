# Viz final private recovery archive — 29 November 2026

The owner ended this project. This branch preserves the final unfinished source and a complete encrypted recovery snapshot before removal from the Mac mini. It is an archive, not a release or an endorsement of the final interface.

The encrypted payload contains the original workspace (including its Git metadata, ignored recovery ZIPs/bundles and local configuration), the legacy migration folder, retained test evidence, Viz simulator project data, installed app binaries and the built preview. Regenerable Xcode intermediates/caches were inventoried for deletion rather than uploaded. Original path mapping and SHA-256 hashes for all 2,290 regular files are inside the archive. Shared photos, unrelated projects, credentials used for GitHub access, global SDKs and simulator runtimes are outside the cleanup scope.

Private recovery files contain credentials/personal material; keep this repository private. Encryption is AES-256-CBC with PBKDF2-HMAC-SHA256 (600,000 iterations), authenticated with encrypt-then-HMAC-SHA256. The random password is delivered separately to the owner and is deliberately absent from GitHub.

## Restore

Clone this archive branch, then run from its root:

```sh
python3 archive-final-20261129/restore.py --output /absolute/new/backup.tar.gz
```

Enter the password from the closure handoff. The script checks every part, authenticates the ciphertext before decrypting, and verifies the decrypted archive SHA-256. It requires Python 3 and OpenSSL/LibreSSL. It refuses to overwrite an existing output.

Inspect the archive and extract into a new empty directory:

```sh
tar -tzf /absolute/new/backup.tar.gz
mkdir /absolute/new/restored-viz
tar -xzf /absolute/new/backup.tar.gz -C /absolute/new/restored-viz
```

`manifest/original-paths.json` maps archived item names to their former locations. `manifest/files.json` records every archived regular-file SHA-256 and size. Read these before moving anything back into place. The ordinary source files in this branch can be browsed without decrypting the private recovery payload.
