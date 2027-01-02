<img src="images/userscripts.png" alt="User Scripts Import icon" width="96" align="right">

# mos-userscripts

A plugin for [MOS](https://docs.mos-official.net/), the Modular Operating System for servers and homelabs. It helps you move your NAS from Unraid: a copy of the folder of the User Scripts plugin becomes cron jobs on MOS's cron page.

## Why this plugin

Many Unraid servers do their own jobs through the User Scripts plugin: copies, clean-ups, checks. MOS 0.6.4 has a cron page, but no import, so every script and its schedule would have to be entered again by hand. A script that calls an Unraid command may then fail at night without anybody noticing. The plugin marks such scripts and brings them in switched off.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/screenshot-1-dark.png">
  <img src="images/screenshot-1.png" alt="User Scripts import: the scripts found, each with its cron time, whether it arrives on or off, and why">
</picture>

*You see every script and its schedule before anything is imported.*

## Install

Open Settings, System Configuration, MOS Hub Settings and add [mos-templates](https://github.com/luuvasara/mos-templates), the list of our plugins and app templates: `https://github.com/luuvasara/mos-templates`. Then install "User Scripts Import" from the hub.

To build the package yourself: `./build.sh` (needs git and Docker) writes `dist/userscripts-*.deb`. `./test.sh` runs the tests.

## Use

1. Copy `config/plugins/user.scripts` from your Unraid flash drive to the server, ex. to `/boot/optional/user.scripts`.
2. Open the plugin page and press "Look at the folder". Nothing is changed. Each script is listed with its time, whether it will be on, and why not.
3. Press "Import". New jobs appear under Settings, Cron, where you can edit, run or switch them on.

A script that has to run before files move between pools can start [mos-mover](https://github.com/luuvasara/mos-mover) itself, with `/usr/bin/plugins/mos-mover run --notify`, once the plan of its moves has been shown.

## What it does

- Scripts go to `/boot/optional/scripts/cron`, so they and their jobs are kept over a restart.
- Hourly, daily, weekly and monthly become the times Unraid uses by default. Custom times are checked before they are used. Scripts that ran at the start of the array get `@reboot`.
- Options for bash or sh on the first line (ex. `-e`, `-u`, `-x`, `-o pipefail`) are kept as a `set` line in the script, because a cron job does not read the first line.
- A script arrives switched off if its first line has an option that cannot be kept (ex. `-l`), or if it names Unraid commands or paths (ex. `mdcmd`, `/mnt/user`), had no schedule, asks for arguments, has a time that is not valid, or needs an interpreter the server does not have.
- A converted script does not start while its previous run is still going. This is one commented line in the script, or the small wrapper for other interpreters.
- An existing job or script file is never changed.

## Limits

- The search for Unraid commands and paths is a text search. Read your scripts before switching them on.
- Cron jobs keep no output and send no message. To keep output, write it to a file on a pool in the script.
- `@reboot` jobs can start before pools are mounted.
- If the Unraid server still runs, its schedules run too.
- At most 200 scripts, each at most 1 MiB, plain text. Links are not followed.
- Using the page needs an admin account.
- MOS's cron page takes no lock. Do not save jobs there while importing.

## Uninstall

Removing the plugin in MOS leaves the imported jobs and scripts in place. Delete the ones you do not want on the cron page. The plugin starts no service.

## Tested

On MOS 0.6.4 (amd64) in a virtual machine: install, import through the page, scheduled runs, a restart and uninstall. Not yet tried: arm64, a folder from a real Unraid server.

GPL-2.0, see `LICENSE`.
