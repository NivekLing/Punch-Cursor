# Punch Cursor

```
PUNCH CURSOR
In memory of Punch (2025.7.26 - 2026.12.11)

Install
  1. Quit the old Punch. Unzip, open Terminal, type  bash  and a space,
     drag in build.sh, press Return.
  2. Drag Punch Cursor onto Applications (Replace if asked). Needs macOS 13+.
  The first build takes a while: there are about 1,700 pictures.

What Punch does (menu bar monkey, or Settings)
  Follow the pointer   as before (default)
  Roam on his own      walks the screen and Dock, climbs windows and lines in
                       the wallpaper. Drag him to pick him up; he kicks, and
                       wriggles free after 5 to 7 seconds.
  Auto                 roams, and now and then comes over to you

Snacks      Feed Punch in the menu, or turn on the bucket: click it for a
            surprise snack, drag it wherever you like.
Pointer     macOS, Classic, Windows 11, Dot, Ring, Banana, Paw, Heart.
Toy         On / Auto / Off. Drag a toy he left behind and he chases you.
Quitting    he walks off, fetches his toy, peeks back and waves (a few
            seconds). Choose Quit again to close at once.

Good to know
  * Wallpaper climbing guesses ledges from level lines in the picture. Video
    or changing wallpapers may not work. Turn it off in Settings.
  * While he roams, clicks on the small area over his body go to him.
  * If anything goes wrong: Cmd+Option+Esc and force quit, or
    killall PunchCursor

A personal fan project in memory of Punch. All of his pictures are drawn by
the scripts in this repository.
```

## Releasing a new version
Change the number in `VERSION`, add a matching `## x.y` section to `CHANGELOG.md`, and push to `main`.
GitHub builds the app and publishes the release.
