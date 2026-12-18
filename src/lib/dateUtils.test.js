import { describe, expect, it } from 'vitest'
import { deadlineDdayText, formatDate, formatDateTime } from './dateUtils'

describe('formatDate', () => {
  it('formats as YYYY.MM.DD with zero padding', () => {
    expect(formatDate(new Date(2026, 0, 5, 9, 3))).toBe('2026.01.05')
  })

  it('returns an empty string for an empty value', () => {
    expect(formatDate(null)).toBe('')
    expect(formatDate('')).toBe('')
  })
})

describe('formatDateTime', () => {
  it('formats as YYYY.MM.DD HH:mm', () => {
    expect(formatDateTime(new Date(2026, 11, 18, 7, 5))).toBe('2026.12.18 07:05')
  })
})

describe('deadlineDdayText', () => {
  const now = new Date(2026, 11, 18, 12, 0, 0)
  const after = (ms) => new Date(now.getTime() + ms)

  it('shows 마감됨 once the deadline has passed', () => {
    expect(deadlineDdayText(after(-1000), now)).toBe('마감됨')
    expect(deadlineDdayText(after(0), now)).toBe('마감됨')
  })

  it('shows D-N for a day or more, rounding up', () => {
    expect(deadlineDdayText(after(24 * 3600 * 1000), now)).toBe('D-1')
    expect(deadlineDdayText(after(2.5 * 24 * 3600 * 1000), now)).toBe('D-3')
  })

  it('shows HH:MM under a day', () => {
    expect(deadlineDdayText(after((2 * 3600 + 30 * 60) * 1000), now)).toBe('02:30')
  })

  it('shows MM:SS in the last minute', () => {
    expect(deadlineDdayText(after(45 * 1000), now)).toBe('00:45')
  })

  it('returns an empty string without a deadline', () => {
    expect(deadlineDdayText(null, now)).toBe('')
  })
})
