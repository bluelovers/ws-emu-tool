#!/usr/bin/env node
/// <reference types="node" />

import fs from 'node:fs';
import { parseArgs } from 'node:util';
import { confirm, intro, isCancel, outro, spinner, text } from '@clack/prompts';
import { convertDirectory, toErrorMessage } from '../index';

const CANCELLED_MESSAGE = 'Cancelled.';
const DEFAULT_DIRECTORY = process.cwd();

const USAGE = [
	'Usage: snes9x-save-file-converter [directory] [options]',
	'',
	'Converts SNES9X save files between Windows (000–009) and Android (0A.frz–0J.frz) formats.',
	'',
	'Arguments:',
	'  directory        Directory containing the save files (defaults to the current directory)',
	'',
	'Options:',
	'  -o, --output <dir>  Output directory (defaults to the input directory)',
	'  -y, --yes           Skip the confirmation prompt',
	'  -h, --help          Show this help',
	'',
].join('\n');

interface CliArgs
{
	/** Directory given on the command line; absent when it should be prompted for */
	directory: string | undefined;
	/** Output directory given on the command line; absent when it defaults to the input directory */
	output: string | undefined;
	/** Skip the confirmation prompt */
	yes: boolean;
	/** Show usage and exit */
	help: boolean;
}

/**
 * Parses command line arguments; throws on unknown options or extra positionals.
 */
function parseCliArgs(argv: readonly string[]): CliArgs
{
	const { values, positionals } = parseArgs({
		args: argv,
		allowPositionals: true,
		options: {
			output: { type: 'string', short: 'o' },
			yes: { type: 'boolean', short: 'y', default: false },
			help: { type: 'boolean', short: 'h', default: false },
		},
	});

	if (positionals.length > 1)
	{
		throw new Error(`Unexpected argument: ${positionals[1]}`);
	}

	return {
		directory: positionals[0],
		output: values.output,
		yes: values.yes === true,
		help: values.help === true,
	};
}

/**
 * Returns an error message when the value is not an existing directory, otherwise `undefined`.
 */
function validateDirectory(value: string | undefined): string
{
	const directory = value ?? '';

	if (directory.length === 0)
	{
		return 'Directory is required';
	}

	let stat: fs.Stats;
	try
	{
		stat = fs.statSync(directory);
	}
	catch
	{
		return 'Directory does not exist';
	}

	if (!stat.isDirectory())
	{
		return 'Path is not a directory';
	}

	return undefined;
}

/**
 * Returns an error message when the value is an existing non-directory path, otherwise `undefined`;
 * a path that does not exist yet is accepted and created during conversion.
 */
function validateOutputDirectory(value: string | undefined): string
{
	const directory = value ?? '';

	if (directory.length === 0)
	{
		return 'Output directory is required';
	}

	try
	{
		if (!fs.statSync(directory).isDirectory())
		{
			return 'Path is not a directory';
		}
	}
	catch
	{
		// Not existing yet: the directory is created when the conversion runs.
	}

	return undefined;
}

async function main(): Promise<void>
{
	let cliArgs: CliArgs;
	try
	{
		cliArgs = parseCliArgs(process.argv.slice(2));
	}
	catch (error)
	{
		outro(`Invalid arguments: ${toErrorMessage(error)}`);
		process.stderr.write(`\n${USAGE}`);
		process.exitCode = 1;
		return;
	}

	if (cliArgs.help)
	{
		process.stdout.write(USAGE);
		return;
	}

	intro(`SNES9X save file converter`);

	let directory = cliArgs.directory;

	if (!directory)
	{
		const input = await text({
			message: 'Directory containing the save files',
			defaultValue: DEFAULT_DIRECTORY,
			validate: (value) => validateDirectory(value || DEFAULT_DIRECTORY),
		});

		if (isCancel(input))
		{
			outro(CANCELLED_MESSAGE);
			return;
		}

		directory = input as string;
	}
	else
	{
		const problem = validateDirectory(directory);
		if (problem)
		{
			outro(`Invalid directory: ${problem}`);
			process.exitCode = 1;
			return;
		}
	}

	const outputDirectory = cliArgs.output ?? directory;

	const outputProblem = validateOutputDirectory(outputDirectory);
	if (outputProblem)
	{
		outro(`Invalid output directory: ${outputProblem}`);
		process.exitCode = 1;
		return;
	}

	if (!cliArgs.yes)
	{
		const proceed = await confirm({
			message: 'Convert save files based on timestamps? Always backup first.',
			initialValue: true,
		});

		if (isCancel(proceed) || proceed !== true)
		{
			outro(CANCELLED_MESSAGE);
			return;
		}
	}

	const progress = spinner();
	progress.start('Converting save files...');

	try
	{
		const result = convertDirectory(directory, outputDirectory);

		progress.stop(`${result.count} file(s) converted.`);

		outro(`${result.count} file(s) converted. Read ${result.logPath} for details`);

		if (result.failures.length > 0)
		{
			process.stderr.write(`\n${result.failures.length} file(s) failed to convert:\n`);
			for (const failure of result.failures)
			{
				process.stderr.write(`  ${failure}\n`);
			}

			process.exitCode = 1;
		}
	}
	catch (error)
	{
		progress.stop('Conversion failed.');

		outro(`Conversion failed: ${toErrorMessage(error)}`);
		process.exitCode = 1;
	}
}

main().catch((error) =>
{
	outro(`Unexpected error: ${toErrorMessage(error)}`);
	process.exitCode = 1;
});
