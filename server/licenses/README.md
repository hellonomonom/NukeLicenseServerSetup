# server/licenses/

Place your Foundry floating license file here (e.g. `foundry.lic`).

## How to get your license file

1. Log in to https://licensing.foundry.com
2. Select your floating license and click **Activate**
3. Enter the **hostname** and **MAC address** of the machine that will run the server
4. Download the generated `.lic` file and place it in this directory

## Important

- The `.lic` file contains a private signature — **never commit it to git**
  (it is gitignored by the root `.gitignore`).
- The `HOST` line in the file must exactly match the server's hostname and
  Ethernet MAC address. If you need to move the server, re-host the license
  on the Foundry portal first.

## Example license file structure

```
HOST myserver 00:11:22:33:44:55 5053
ISV foundry port=4101
LICENSE nuke_r nuke 7.0 permanent 5 share=h min_checkout=1 \
    _ck=xxxxxxxxxxxx sig="..."
```
