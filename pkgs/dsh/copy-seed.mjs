import { execFileSync } from 'node:child_process';
import { cp } from 'node:fs/promises';

// fs.cp preserves the store's read-only modes. Only relax the copies from
// the immutable seed, never backups, injected skills or existing user state.
export async function copySeed(source, destination, options) {
  await cp(source, destination, options);
  const seed = '/opt/dsh/seed';
  if (source === seed) {
    execFileSync('chmod', ['-R', 'u+w', '--', `${destination}/profiles`, `${destination}/BUNDLED_VERSIONS`]);
  } else if (source.startsWith(`${seed}/`)) {
    execFileSync('chmod', ['-R', 'u+w', '--', destination]);
  }
}
