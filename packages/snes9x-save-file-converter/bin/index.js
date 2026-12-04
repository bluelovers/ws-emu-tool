#!/usr/bin/env node
"use strict";
/// <reference types="node" />
Object.defineProperty(exports, "__esModule", { value: true });
const tslib_1 = require("tslib");
const node_fs_1 = tslib_1.__importDefault(require("node:fs"));
const node_util_1 = require("node:util");
const prompts_1 = require("@clack/prompts");
const index_1 = require("../index");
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
/**
 * Parses command line arguments; throws on unknown options or extra positionals.
 */
function parseCliArgs(argv) {
    const { values, positionals } = (0, node_util_1.parseArgs)({
        args: argv,
        allowPositionals: true,
        options: {
            output: { type: 'string', short: 'o' },
            yes: { type: 'boolean', short: 'y', default: false },
            help: { type: 'boolean', short: 'h', default: false },
        },
    });
    if (positionals.length > 1) {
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
function validateDirectory(value) {
    const directory = value !== null && value !== void 0 ? value : '';
    if (directory.length === 0) {
        return 'Directory is required';
    }
    let stat;
    try {
        stat = node_fs_1.default.statSync(directory);
    }
    catch {
        return 'Directory does not exist';
    }
    if (!stat.isDirectory()) {
        return 'Path is not a directory';
    }
    return undefined;
}
/**
 * Returns an error message when the value is an existing non-directory path, otherwise `undefined`;
 * a path that does not exist yet is accepted and created during conversion.
 */
function validateOutputDirectory(value) {
    const directory = value !== null && value !== void 0 ? value : '';
    if (directory.length === 0) {
        return 'Output directory is required';
    }
    try {
        if (!node_fs_1.default.statSync(directory).isDirectory()) {
            return 'Path is not a directory';
        }
    }
    catch {
        // Not existing yet: the directory is created when the conversion runs.
    }
    return undefined;
}
async function main() {
    var _a;
    let cliArgs;
    try {
        cliArgs = parseCliArgs(process.argv.slice(2));
    }
    catch (error) {
        (0, prompts_1.outro)(`Invalid arguments: ${(0, index_1.toErrorMessage)(error)}`);
        process.stderr.write(`\n${USAGE}`);
        process.exitCode = 1;
        return;
    }
    if (cliArgs.help) {
        process.stdout.write(USAGE);
        return;
    }
    (0, prompts_1.intro)(`SNES9X save file converter`);
    let directory = cliArgs.directory;
    if (!directory) {
        const input = await (0, prompts_1.text)({
            message: 'Directory containing the save files',
            defaultValue: DEFAULT_DIRECTORY,
            validate: (value) => validateDirectory(value || DEFAULT_DIRECTORY),
        });
        if ((0, prompts_1.isCancel)(input)) {
            (0, prompts_1.outro)(CANCELLED_MESSAGE);
            return;
        }
        directory = input;
    }
    else {
        const problem = validateDirectory(directory);
        if (problem) {
            (0, prompts_1.outro)(`Invalid directory: ${problem}`);
            process.exitCode = 1;
            return;
        }
    }
    const outputDirectory = (_a = cliArgs.output) !== null && _a !== void 0 ? _a : directory;
    const outputProblem = validateOutputDirectory(outputDirectory);
    if (outputProblem) {
        (0, prompts_1.outro)(`Invalid output directory: ${outputProblem}`);
        process.exitCode = 1;
        return;
    }
    if (!cliArgs.yes) {
        const proceed = await (0, prompts_1.confirm)({
            message: 'Convert save files based on timestamps? Always backup first.',
            initialValue: true,
        });
        if ((0, prompts_1.isCancel)(proceed) || proceed !== true) {
            (0, prompts_1.outro)(CANCELLED_MESSAGE);
            return;
        }
    }
    const progress = (0, prompts_1.spinner)();
    progress.start('Converting save files...');
    try {
        const result = (0, index_1.convertDirectory)(directory, outputDirectory);
        progress.stop(`${result.count} file(s) converted.`);
        (0, prompts_1.outro)(`${result.count} file(s) converted. Read ${result.logPath} for details`);
        if (result.failures.length > 0) {
            process.stderr.write(`\n${result.failures.length} file(s) failed to convert:\n`);
            for (const failure of result.failures) {
                process.stderr.write(`  ${failure}\n`);
            }
            process.exitCode = 1;
        }
    }
    catch (error) {
        progress.stop('Conversion failed.');
        (0, prompts_1.outro)(`Conversion failed: ${(0, index_1.toErrorMessage)(error)}`);
        process.exitCode = 1;
    }
}
main().catch((error) => {
    (0, prompts_1.outro)(`Unexpected error: ${(0, index_1.toErrorMessage)(error)}`);
    process.exitCode = 1;
});
//# sourceMappingURL=index.js.map