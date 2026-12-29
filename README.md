# Fuse Box

Named sets of addons, and what each addon costs. For WoW Forever.

- **Sets**: tick which addons belong to Raiding, Leveling, Gold or anything you name. "Save what's on now" makes a set
  from the current state. Sets are shared by all your characters.
- **Switching**: pick a set and see exactly what turns on and off before anything happens. Confirm, and it applies and
  reloads the UI. One step goes back to whatever was on before.
- **Always on**: addons you pin stay on in every set. Xlibris and Fuse Box always are.
- **Dependencies**: ticking an addon ticks what it needs. Turning one off warns when something still needs it, by name.
  A set with an addon that can't load says so, and why.
- **Unsorted**: an addon installed after a set was saved is shown as unsorted there, and a switch leaves it as it is.
- **Memory**: every loaded addon, biggest first, with its average CPU time per frame and a total per set. An addon that
  isn't loaded shows its last measurement with the date, or a dash.

Open it with `/fuse` (or `/fusebox`). The Settings page decides who a switch changes (this character or every one), what
happens in combat and in instances, what a switch does with unsorted addons, and when memory is measured.

Going back one switch restores the character you are on. After a switch for every character, the others keep what that
switch gave them: the game doesn't tell addons what other characters had on.

## Install

Needs [**Xlibris**](https://github.com/Pariah/xlibris) (the look and window it shares with its sibling addons). Copy the
`Xlibris` and `FuseBox` folders into `World of Warcraft/_forever_/Interface/AddOns/`, then restart the game.

## License

MIT, see [LICENSE](LICENSE).
