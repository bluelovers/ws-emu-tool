/// <reference types="node" />
/** EntryQuery node:test 測試 */
import { describe, test } from 'node:test';
import type { IEntryQueryResult } from '../lib/entry-query';
import { _isEntryQueryResultError } from '../lib/entry-query';
import { _loadCheatTable } from './lib/helpers/load-cheat-table';
import { _deriveFoldedLeaf } from './lib/helpers/derive-folded-leaf';
import { entryQueryTestGroups } from './fixtures/entry-query-test-cases';

const table = _loadCheatTable();

/**
 * 將查詢結果投影為純資料（去除 records 的條目實例）供快照使用
 */
function _projectResult(result: IEntryQueryResult): Record<string, unknown>
{
	if (_isEntryQueryResultError(result))
	{
		return { success: false, error: result.error, error_code: result.error_code }
	}

	return { success: true, total: result.total, limit: result.limit ?? null, returned: result.returned }
}

for (const group of entryQueryTestGroups)
{
	describe(group.name, () =>
	{
		for (const testCase of group.testCases)
		{
			test(testCase.name, (t: test.TestContext) =>
			{
				const result = table.findEntries(testCase.input);

				if (testCase.expectedError !== undefined)
				{
					if (!_isEntryQueryResultError(result))
					{
						t.assert.fail('查詢應回傳失敗');
					}
					t.assert.strictEqual(result.error_code, testCase.expectedError);
				}
				else
				{
					if (_isEntryQueryResultError(result))
					{
						t.assert.fail(`查詢應成功：${result.error}`);
					}
					t.assert.ok(result.total >= 1, '應至少匹配 1 筆');
					t.assert.ok(result.total >= result.returned, 'total 應大於等於 returned');
					if (testCase.input.limit !== undefined)
					{
						t.assert.strictEqual(result.returned, testCase.input.limit, 'returned 應等於 limit');
					}
				}

				t.assert.snapshot(_projectResult(result));
			});
		}
	});
}

test('依位址精確比對', (t: test.TestContext) =>
{
	const leaf = table.filterEntries((entry) => entry.address !== '0' && entry.address !== '')[0];
	t.assert.ok(leaf, '應存在值條目');

	const result = table.findEntries({ addr: leaf.address });
	if (_isEntryQueryResultError(result))
	{
		t.assert.fail(`位址查詢應成功：${result.error}`);
	}
	t.assert.ok(result.total >= 1, '應至少匹配 1 筆');
});

test('位址計算後比對', (t: test.TestContext) =>
{
	const target = _deriveFoldedLeaf(table);
	t.assert.ok(target, '應存在可解析的多段位址值條目');
	t.assert.notStrictEqual(target.folded, target.raw, '折疊後查詢字串應與原始位址不同');

	const result = table.findEntries({ addrComputed: target.folded });
	if (_isEntryQueryResultError(result))
	{
		t.assert.fail(`計算後位址查詢應成功：${result.error}`);
	}
	t.assert.ok(result.records.some((record) => record.address === target.raw), '計算後比對應命中原始位址條目');
});

test('位址計算後比對：模組不符不命中', (t: test.TestContext) =>
{
	const result = table.findEntries({ addrComputed: '"__no_such_module__"+0x0' });
	if (_isEntryQueryResultError(result))
	{
		t.assert.fail(`計算後位址查詢應成功：${result.error}`);
	}
	t.assert.strictEqual(result.total, 0, '不存在的模組不應命中任何條目');
});

test('parentId=-1 僅頂層', (t: test.TestContext) =>
{
	const result = table.findEntries({ parentId: -1 });
	if (_isEntryQueryResultError(result))
	{
		t.assert.fail(`僅頂層查詢應成功：${result.error}`);
	}
	t.assert.strictEqual(result.total, table.entries.length, '僅頂層應等於頂層筆數');
});

test('依父層 ID 查詢群組子條目', (t: test.TestContext) =>
{
	const group = table.filterEntries((entry) => entry.groupHeader && entry.children.length > 0)[0];
	t.assert.ok(group, '應存在有子條目的群組');

	const result = table.findEntries({ parentId: group.numericId });
	if (_isEntryQueryResultError(result))
	{
		t.assert.fail(`父層查詢應成功：${result.error}`);
	}
	t.assert.strictEqual(result.total, group.children.length, '父層子筆數應一致');
});
