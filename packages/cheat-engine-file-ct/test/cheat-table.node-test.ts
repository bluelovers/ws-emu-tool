/// <reference types="node" />
/** CheatTable node:test 測試 */
import { test } from 'node:test';
import { CheatTable } from '../lib/cheat-table';
import { _loadCheatTable } from './lib/helpers/load-cheat-table';
import { CE_MODULE_ADDRESS_PATTERN } from './fixtures/cheat-table-test-cases';

const table = _loadCheatTable();

test('頂層與全層級筆數', (t: test.TestContext) =>
{
	const top = table.entries;
	const total = table.filterEntries(() => true).length;
	t.assert.ok(top.length > 0, '應有頂層條目');
	t.assert.ok(total >= top.length, '全層級筆數應大於等於頂層');
	t.assert.snapshot({ topLevelCount: top.length, totalEntries: total });
});

test('依描述查找條目', (t: test.TestContext) =>
{
	const source = table.entries[0];
	t.assert.ok(source, '應有頂層條目');

	const found = table.findEntryByDescription(source.descriptionText);
	t.assert.ok(found, '應可依描述找到條目');
	t.assert.strictEqual(found.descriptionText, source.descriptionText, '找到的描述應相符');
});

test('群組條目與子條目的父層連結', (t: test.TestContext) =>
{
	const group = table.filterEntries((entry) => entry.groupHeader && entry.children.length > 0)[0];
	t.assert.ok(group, '應存在有子條目的群組');

	for (const child of group.children)
	{
		t.assert.strictEqual(child.parent?.raw, group.raw, '子條目的 parent 應指向群組');
	}
	t.assert.snapshot({
		description: group.description,
		children: group.children.map((child) => child.description),
	});
});

test('模組位址格式', (t: test.TestContext) =>
{
	const leaf = table.filterEntries((entry) => entry.address !== '0' && entry.address !== '')[0];
	t.assert.ok(leaf, '應存在值條目');
	t.assert.match(leaf.address, CE_MODULE_ADDRESS_PATTERN, '位址應為模組+offset 格式');
	t.assert.ok(leaf.variableType.length > 0, '應有變數型別');
	t.assert.snapshot({ address: leaf.address, variableType: leaf.variableType });
});

test('頂層描述清單', (t: test.TestContext) =>
{
	const descriptions = table.entries.map((entry) => entry.description);
	t.assert.ok(descriptions.length > 0, '應有頂層描述');
	t.assert.snapshot(descriptions);
});

test('序列化 round-trip', (t: test.TestContext) =>
{
	const xml = table.toString();
	t.assert.strictEqual(new CheatTable(xml).toString(), xml);
});
