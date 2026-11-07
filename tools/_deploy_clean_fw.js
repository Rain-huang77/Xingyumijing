const fs = require('fs');
const path = require('path');

const root = process.cwd();
const srcRoot = path.join(root, 'tools', '_fw_payload');

function rm(p) {
  const full = path.isAbsolute(p) ? p : path.join(root, p);
  if (!fs.existsSync(full)) return;
  fs.rmSync(full, { recursive: true, force: true });
  console.log('del', p);
}

function cpDir(from, to) {
  fs.mkdirSync(to, { recursive: true });
  for (const ent of fs.readdirSync(from, { withFileTypes: true })) {
    const a = path.join(from, ent.name);
    const b = path.join(to, ent.name);
    if (ent.isDirectory()) cpDir(a, b);
    else {
      fs.copyFileSync(a, b);
      console.log('cp', path.relative(root, b));
    }
  }
}

console.log('=== DELETE test content ===');
[
  'scenes/farm.tscn', 'scenes/farm.gd', 'scenes/farm.gd.uid',
  'scenes/prefabs',
  'node_2d.tscn',
  'assets/sprites',
  'scripts/pixel_sprites.gd', 'scripts/pixel_sprites.gd.uid',
  'tools/export_sprites.gd', 'tools/export_sprites.gd.uid',
].forEach(rm);

// old farm folder if we recreate — wipe scenes/player hud farm boot etc then copy fresh
// Keep structure: remove old player/hud/farm dirs content by replacing via copy
console.log('=== COPY clean payload ===');
if (!fs.existsSync(srcRoot)) {
  console.error('missing payload', srcRoot);
  process.exit(1);
}
cpDir(srcRoot, root);

// remove stale uid for rewritten scripts (Godot regenerates)
const staleUids = [
  'scenes/farm/farm.gd.uid',
  'scenes/player/player.gd.uid',
  'scenes/hud/hud.gd.uid',
  'scenes/boot/boot.gd.uid',
  'scenes/town/town.gd.uid',
  'scenes/suburb/suburb.gd.uid',
  'scenes/dungeon/dungeon_gate.gd.uid',
  'scripts/hd2d.gd.uid',
];
// don't delete uids aggressively — ok either way

console.log('=== DONE ===');
console.log('main_scene should be res://scenes/boot/boot.tscn');
