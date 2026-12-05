/// <reference types="node" />
/** PathQuery node:test 測試 */
import { describe, test } from 'node:test';
import type { IPathQueryResult } from '../lib/cheat-path';
import { _isPathQueryResultError } from '../lib/cheat-path';
import { isCeAddressComputedEqual } from '../lib/address/ce-address';
import { _loadCheatTable } from './lib/helpers/load-cheat-table';
import { _deriveFoldedLeaf } from './lib/helpers/derive-folded-leaf';
import { pathQueryTestGroups } from './fixtures/path-query-test-cases';

const table = _loadCheatTable();

/**
 * 將查詢結果投影為純資料（record 取描述、path 僅留純值欄位）供快照使用
 */
function _projectResult(result: IPathQueryResult): Record<string, unknown>
{
	if (_isPathQueryResultError(result))
	{
		return { success: false, error: result.error, error_code: result.error_code }
	}

	return {
		success: true,
		depth: result.depth,
		record: result.record.description,
		path: result.path.map((step) => ({
			index: step.index,
			description: step.description,
			wildcard: step.wildcard ?? null,
			matched: step.matched ?? null,
		})),
	}
}

for (const group of pathQueryTestGroups)
{
	describe(group.name, () =>
	{
		for (const testCase of group.testCases)
		{
			test(testCase.name, (t: test.TestContext) =>
			{
				const result = table.findEntryByPath(testCase.input);

				if (testCase.expectedError !== undefined)
				{
					if (!_isPathQueryResultError(result))
					{
						t.assert.fail('路徑查詢應回傳失敗');
					}
					t.assert.strictEqual(result.error_code, testCase.expectedError);
				}
				else
				{
					if (_isPathQueryResultError(result))
					{
						t.assert.fail(`路徑查詢應成功：${result.error}`);
					}
					t.assert.strictEqual(result.depth, testCase.input.steps.length, '深度應等於步驟數');
					t.assert.ok(result.record.descriptionText.length > 0, '應有最終條目');

					const firstStep = testCase.input.steps[0];
					if (testCase.input.steps.length === 1 && typeof firstStep === 'object' && firstStep !== null && 'text' in firstStep)
					{
						t.assert.strictEqual(result.record.descriptionText, firstStep.text, '最終條目應與 text 完全相符');
					}
				}

				t.assert.snapshot(_projectResult(result));
			});
		}
	});
}

test('全數路徑查詢', (t: test.TestContext) =>
{
	const result = table.findEntryByPathAll({ steps: [{ re: '技術力' }] });
	if (_isPathQueryResultError(result))
	{
		t.assert.fail(`全數查詢應成功：${result.error}`);
	}
	t.assert.ok(result.total >= 1, '應至少 1 筆完整匹配');
	t.assert.strictEqual(result.results.length, result.total, 'results 長度應等於 total');
	t.assert.snapshot({ total: result.total });
});

test('路徑條件步驟的位址計算後比對', (t: test.TestContext) =>
{
	const target = _deriveFoldedLeaf(table);
	t.assert.ok(target, '應存在可解析的多段位址值條目');

	const result = table.findEntryByPath({ steps: [{ addrComputed: target.folded }] });
	if (_isPathQueryResultError(result))
	{
		t.assert.fail(`路徑查詢應成功：${result.error}`);
	}
	t.assert.ok(isCeAddressComputedEqual(result.record.address, target.folded), '最終條目位址計算後應與查詢相符');
});
