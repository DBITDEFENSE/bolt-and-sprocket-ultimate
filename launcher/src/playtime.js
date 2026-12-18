'use strict';
// Only the saved match duration crosses IPC. Godot owns and replaces the
// profile, including when a player finishes a match without quitting.
const fs = require('node:fs/promises');
const path = require('node:path');

function profileFile(graphicsFile) {
  return path.join(path.dirname(graphicsFile), 'gravelight_profile.json');
}

async function load(file) {
  try {
    const seconds = JSON.parse(await fs.readFile(file, 'utf8'))?.playtime_seconds;
    return Number.isFinite(seconds) && seconds >= 0 && seconds <= Number.MAX_SAFE_INTEGER
      ? Math.floor(seconds) : 0;
  } catch {
    return 0;
  }
}

module.exports = { profileFile, load };
