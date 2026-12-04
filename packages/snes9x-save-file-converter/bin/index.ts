#!/usr/bin/env node
/// <reference types="node" />

import * as fs from 'node:fs';
import * as path from 'node:path';
import process from 'node:process';
import { confirm, intro, isCancel, outro, spinner, text } from '@clack/prompts';
import { convertDirectory, LOG_FILE_NAME } from '../index';

const CANCELLED_MESSAGE = 'Cancelled.';

async function main(): Promise<void>
{
	intro(`SNES9X save file converter`);

	const input = await text({
		message: 'Directory containing the save files',
		defaultValue: process.cwd(),
		validate: (value) =>
		{
			if (value.length === 0)
			{
				return 'Directory is required';
			}

			let stat: fs.Stats;
			try
			{
				stat = fs.statSync(value);
			}
			catch
			{
				return 'Directory does not exist';
			}

			if (!stat.isDirectory())
			{
				return 'Path is not a directory';
			}
		},
	});

	if (isCancel(input))
	{
		outro(CANCELLED_MESSAGE);
		return;
	}

	const directory = input as string;

	const proceed = await confirm({
		message: 'Convert save files based on timestamps? Always back up first.',
		initialValue: true,
	});

	if (isCancel(proceed) || !proceed)
	{
		outro(CANCELLED_MESSAGE);
		return;
	}

	const progress = spinner();
	progress.start('Converting save files...');

	try
	{
		const result = convertDirectory(directory);

		progress.stop(`${result.count} file(s) converted.`);

		outro(`${result.count} file(s) converted. Read ${path.join(directory, LOG_FILE_NAME)} for details`);
	}
	catch (error)
	{
		progress.stop('Conversion failed.');

		outro(`Conversion failed: ${error instanceof Error ? error.message : String(error)}`);
		process.exitCode = 1;
	}
}

main().catch((error) =>
{
	outro(`Unexpected error: ${error instanceof Error ? error.message : String(error)}`);
	process.exitCode = 1;
});
