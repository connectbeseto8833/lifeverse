import { expect, test } from 'vitest'
import { formatDate, formatNumber } from './format'

test('formats dates and numbers using the requested locale', () => {
  const date = new Date(2026, 11, 7, 12)
  expect(formatDate(date, 'en-US')).toBe('12/7/2026')
  expect(formatNumber(1000, 'ko-KR')).toBe('1,000')
})
