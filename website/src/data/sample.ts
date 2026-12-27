import source from '../../../Apps/Mac/Starting/SamplePullRequest.swift?raw';
import { parseDiff } from '../lib/review/diff';
import { readSample } from '../lib/swift';

export const sample = readSample(source);
export const files = parseDiff(sample.diff);
