import { GameFailure } from '../business/Models';

export class JsonReader {
  private readonly failure: () => GameFailure;
  private readonly maxInteger: number;

  constructor(failure: () => GameFailure, maxInteger: number = Number.MAX_SAFE_INTEGER) {
    this.failure = failure;
    this.maxInteger = maxInteger;
  }

  parse(body: string): Record<string, Object> {
    let value: Object;
    try { value = JSON.parse(body) as Object; } catch { throw this.failure(); }
    return this.record(value);
  }

  record(value: Object | null | undefined): Record<string, Object> {
    if (value === null || typeof value !== 'object' || Array.isArray(value)) { throw this.failure(); }
    return value as Record<string, Object>;
  }

  array(value: Object | null | undefined, max: number = Infinity, min: number = 0): Object[] {
    if (!Array.isArray(value) || value.length < min || value.length > max) { throw this.failure(); }
    return value as Object[];
  }

  text(value: Object | null | undefined, nonempty: boolean = false, max: number = Infinity): string {
    if (typeof value !== 'string' || (nonempty && value.length === 0) || value.length > max) { throw this.failure(); }
    return value;
  }

  optionalText(value: Object | null | undefined): string | undefined {
    return value === undefined ? undefined : this.text(value);
  }

  integer(value: Object | null | undefined, max: number = this.maxInteger, min: number = 0): number {
    if (typeof value !== 'number' || !Number.isInteger(value) || value < min || value > max) { throw this.failure(); }
    return value;
  }

  bool(value: Object | null | undefined): boolean {
    if (typeof value !== 'boolean') { throw this.failure(); }
    return value;
  }

  optionalBool(value: Object | null | undefined): boolean | undefined {
    return value === undefined ? undefined : this.bool(value);
  }

  date(value: Object | null | undefined, required: boolean = false): string {
    const text: string = this.text(value, required);
    if (text.length > 0 && !Number.isFinite(Date.parse(text))) { throw this.failure(); }
    return text;
  }

  oneOf(value: Object | null | undefined, options: string[]): string {
    const text: string = this.text(value);
    if (options.indexOf(text) < 0) { throw this.failure(); }
    return text;
  }

  stringArray(value: Object | null | undefined): string[] {
    const values: Object[] = this.array(value);
    const result: string[] = [];
    for (let i: number = 0; i < values.length; i++) { result.push(this.text(values[i])); }
    return result;
  }
}
