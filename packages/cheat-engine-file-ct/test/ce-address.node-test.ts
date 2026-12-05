/// <reference types="node" />
/** CE 位址解析 node:test 測試 */
import { describe, test } from 'node:test';
import {
	splitCeAddress,
	sumCeAddressSegments,
	parseCeAddress,
	isCeAddressComputedEqual,
} from '../lib/address/ce-address';
import {
	ceAddressSplitTestCases,
	ceAddressSumTestCases,
	ceAddressParseTestCases,
	ceAddressEqualTestCases,
} from './fixtures/ce-address-test-cases';

describe('splitCeAddress', () =>
{
	for (const testCase of ceAddressSplitTestCases)
	{
		test(testCase.name, (t: test.TestContext) =>
		{
			t.assert.deepStrictEqual(splitCeAddress(testCase.input), testCase.expected);
		});
	}
});

describe('sumCeAddressSegments', () =>
{
	for (const testCase of ceAddressSumTestCases)
	{
		test(testCase.name, (t: test.TestContext) =>
		{
			t.assert.strictEqual(sumCeAddressSegments(testCase.input), testCase.expected);
		});
	}
});

describe('parseCeAddress', () =>
{
	for (const testCase of ceAddressParseTestCases)
	{
		test(testCase.name, (t: test.TestContext) =>
		{
			t.assert.deepStrictEqual(parseCeAddress(testCase.input), testCase.expected);
		});
	}
});

describe('isCeAddressComputedEqual', () =>
{
	for (const testCase of ceAddressEqualTestCases)
	{
		test(testCase.name, (t: test.TestContext) =>
		{
			t.assert.strictEqual(isCeAddressComputedEqual(testCase.a, testCase.b), testCase.expected);
		});
	}
});
