#!/usr/bin/env bash
# Installs the package the way an npm user would, since running from the repo hides a missing file or a bad export.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

cd "$root"
npm pack --silent --pack-destination "$work"
tarball=$(ls "$work"/*.tgz)
tar -xzOf "$tarball" package/LICENSE >/dev/null

mkdir "$work/app"
cd "$work/app"
cat > package.json <<'JSON'
{ "name": "consumer", "private": true, "type": "module" }
JSON
cat > check.test.ts <<'TS'
import { DatabaseSync } from 'node:sqlite';
import { describe, it } from 'node:test';
import { runStoreConformance } from 'etchd-base/conformance';
import { createSqliteStore, fromNodeSqlite } from 'etchd-sqlite-libsql';

runStoreConformance({
  name: 'sqlite',
  create: () => createSqliteStore(fromNodeSqlite(new DatabaseSync(':memory:'))),
  describe: (name, fn) => void describe(name, fn),
  it: (name, fn) => void it(name, fn),
});
TS
version_of() { node -p "require('$root/package.json').devDependencies['$1']"; }
npm install --silent --no-audit --no-fund "$tarball" "etchd-base@$(version_of etchd-base)" \
  "typescript@$(version_of typescript)" "@types/node@$(version_of @types/node)"
npx tsc --noEmit --strict --skipLibCheck false --target es2025 --module nodenext --types node check.test.ts
npx tsc --noEmit --strict --skipLibCheck false --target es2025 --module esnext --moduleResolution bundler --types node check.test.ts
node --test check.test.ts
