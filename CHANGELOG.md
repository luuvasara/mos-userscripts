# Changelog

## Unreleased

- Options on a script's first line (ex. `#!/bin/bash -e`, `-eu`, `-x`, `-o pipefail`) are kept as a `set` line in the imported script. A script with an option that cannot be kept (ex. `-l`) arrives switched off, with the reason. Scripts imported earlier are not changed: add the `set` line to them on the cron page.

## 2027.101.1

- Your settings stay when the plugin is installed over itself: the package no longer brings a settings file, the defaults are in the program.
- The example folder and log file on the page are inside appdata: a folder at the top of a pool shows up as a share where the pools are joined into one.
- The package takes its homepage, author and support link from the hub entry.

## 2026.1231.2

- Words in tinted boxes and chips are written in the text colour, so that they can be read in the light theme too (orange on light orange was 2.1:1). The tint and the icon keep the colour.
- The Plugins page shows the plugin's picture, the one the hub shows, instead of a one-colour symbol.

## 0.1.2

- Help buttons on touch screens: a tap now opens the explanation and it stays open; a tap elsewhere closes it.

## 0.1.1

- A folder with no User Scripts in it yet is no longer shown as an error: the page explains how to bring the scripts over.

## 0.1.0

- First version.
