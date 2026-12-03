
import dotenv from 'dotenv';
import { __ROOT, __TEST_CACHE } from '../__root';
import { basename, join } from 'upath2';
import { fsStatExistsSync } from 'fs-stat';
import { copyFileSync } from 'node:fs';

dotenv.config({
	path: join(__ROOT, '.env'),
	override: true,
});

const { CHEAT_ENGINE_PATH, CHEAT_ENGINE_MCP_BRIDGE_PATH } = process.env;

console.dir({
	CHEAT_ENGINE_PATH,
	CHEAT_ENGINE_MCP_BRIDGE_PATH,
});

[
	CHEAT_ENGINE_PATH,
	CHEAT_ENGINE_MCP_BRIDGE_PATH,
].forEach((path) => {
	console.dir({
		path,
		exists: fsStatExistsSync(path!, {}),
	});
});

[
	join(CHEAT_ENGINE_PATH!, 'celua.txt')
].forEach((path) => {
	console.dir({
		path,
		exists: fsStatExistsSync(path!, {}),
	});
	copyFileSync(path, join(__TEST_CACHE, basename(path)));
});
