/// <reference types="node" />
/**
 * zhRegExpWithPluginEnabled 建構行為探針：驗證 temp.ts 各建構形式的實際語意
 */
import { zhRegExpWithPluginEnabled } from 'regexp-cjk-with-plugin-enabled';

const imported = zhRegExpWithPluginEnabled as any;
const inst = new zhRegExpWithPluginEnabled('惑星');
console.log('[1] ctor name:', inst.constructor?.name, '| instanceof imported:', inst instanceof imported, '| ctor===imported:', inst.constructor === imported);

const fromRe = new zhRegExpWithPluginEnabled(/惑星/ig);
console.log('[2] form2 RegExp direct:', String(fromRe), '| flags:', fromRe.flags);

const rebuilt = new zhRegExpWithPluginEnabled(inst);
console.log('[3] rebuild from instance:', String(rebuilt));

const g = new zhRegExpWithPluginEnabled(/惑星/g);
console.log('[4] g test1:', g.test('惑星'), 'lastIndex:', g.lastIndex, '| test2:', g.test('惑星'), 'lastIndex:', g.lastIndex);

console.log('[5] is RegExp:', inst instanceof RegExp, '| source:', inst.source, '| flags:', JSON.stringify(inst.flags));

const dot = new zhRegExpWithPluginEnabled('a.b');
console.log('[9] a.b ->', String(dot), '| aXb(any):', dot.test('aXb'), '| a.b(literal):', dot.test('a.b'));

const plus = new zhRegExpWithPluginEnabled('ab+');
console.log('[10] ab+ ->', String(plus), '| abb(quant):', plus.test('abb'), '| ab+(literal):', plus.test('ab+'));

const q = new zhRegExpWithPluginEnabled('ab?');
console.log('[11] ab? ->', String(q), '| ab:', q.test('ab'), '| a:', q.test('a'), '| ab?(literal):', q.test('ab?'));

const star = new zhRegExpWithPluginEnabled('ab*');
console.log('[12] ab* ->', String(star), '| a:', star.test('a'), '| abbb:', star.test('abbb'));

const alt = new zhRegExpWithPluginEnabled('a|bc');
console.log('[13] a|bc ->', String(alt), '| a:', alt.test('a'), '| bc:', alt.test('bc'));

const escaped = new zhRegExpWithPluginEnabled('a\\.b\\+c');
console.log('[14] a\\.b\\+c ->', String(escaped), '| a.b+c:', escaped.test('a.b+c'), '| aXb+c:', escaped.test('aXb+c'));
