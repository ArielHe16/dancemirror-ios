//
//  AudioAlignmentService.swift
//  DanceMirror
//
//  音频对齐服务 —— Chroma / MFCC 融合对齐
//
//  根本改进：
//  单纯能量包络遇到前奏、弱拍、重复段落时容易被边界或相似能量段误导。
//  本方案融合三类特征：
//  - Chroma：旋律/和声走向，对音色和录音设备相对稳健
//  - MFCC：频谱形状，补充节奏与音色结构
//  - log-RMS onset：保留强弱起伏，帮助区分重复旋律片段
//
//  流程：
//  1. extractPCM: 读取 PCM → 单声道 → 抗混叠降采样 → 线性重采样到 8000 Hz
//     最多分析前 maxAnalysisSeconds 秒，避免超长视频 OOM
//  2. buildSpectralFeatures: 1024 点 FFT，提取 Chroma、MFCC、log-RMS
//  3. 阶段一（粗搜索）：降采样特征，在业务合理的 ±15s 窗口内搜索
//  4. 阶段二（细搜索）：32ms 帧移，粗结果 ±spectralFineSearchSec 范围精搜
//  5. Z-score 评估置信度
//
//  偏移量约定：
//    practiceDisplayTime = teacherTime + offsetSeconds
//    offsetSeconds > 0 → 练习视频晚录制（学生音乐开始晚）
//    offsetSeconds < 0 → 练习视频早录制（学生音乐开始早）
//

import Foundation
import AVFoundation
import Accelerate

// MARK: - 对齐结果

struct AudioAlignmentResult: Sendable {
    /// 偏移量（秒）
    /// practiceDisplayTime = teacherTime + offsetSeconds
    /// > 0：练习视频晚录制（学生音乐开始晚）；< 0：练习视频早录制（学生音乐开始早）
    let offsetSeconds: Double
    let confidence: Double

    nonisolated var descriptionText: String {
        let a = abs(offsetSeconds)
        guard a >= 0.05 else { return "视频已对齐，无需调整" }
        if offsetSeconds > 0 {
            return String(format: "练习视频比老师视频晚 %.1f 秒开始录制", a)
        } else {
            return String(format: "练习视频比老师视频早 %.1f 秒开始录制", a)
        }
    }

    nonisolated var confidenceColor: String {
        switch confidence {
        case 0.7...: return "green"
        case 0.4..<0.7: return "orange"
        default: return "red"
        }
    }
}

// MARK: - 服务

actor AudioAlignmentService {
    static let shared = AudioAlignmentService()
    private init() {}

    // 降采样目标采样率
    private let targetSampleRate: Double = 8000

    /// 最大搜索偏移量（秒）—— 舞蹈练习录制通常在 ±5s 内，自动对齐只搜索业务合理的 ±15s 窗口。
    private let maxSearchSeconds: Double = VideoAlignmentPolicy.maximumTrustedOffset

    /// 每路视频最多分析的音频时长（秒），避免 OOM
    private let maxAnalysisSeconds: Double = 180.0

    private let spectralFrameLen = 1024
    private let spectralHopLen = 256
    private let coarseFeatureStride = 8
    private let spectralFineSearchSec: Double = 4.0

    private struct SpectralFeatures {
        let chroma: [[Float]]
        let mfcc: [[Float]]
        let onset: [Float]
        let stepSec: Double

        var count: Int { min(chroma.count, mfcc.count, onset.count) }
    }

    // MARK: - 公开方法

    func alignVideos(teacherVideoURL: URL, practiceVideoURL: URL) async -> AudioAlignmentResult? {
        do {
            print("🎵 Chroma/MFCC 融合对齐开始...")

            async let tTask = extractPCM(from: teacherVideoURL)
            async let pTask = extractPCM(from: practiceVideoURL)
            let (teacherPCM, practicePCM) = try await (tTask, pTask)

            let avgRate = (teacherPCM.sampleRate + practicePCM.sampleRate) / 2.0

            guard teacherPCM.samples.count >= spectralFrameLen * 4,
                  practicePCM.samples.count >= spectralFrameLen * 4 else {
                print("⚠️ 音频太短，跳过对齐")
                return nil
            }

            let tDurSec = Double(teacherPCM.samples.count) / avgRate
            let pDurSec = Double(practicePCM.samples.count) / avgRate
            print("🎧 老师 \(String(format:"%.1f",tDurSec))s, 练习 \(String(format:"%.1f",pDurSec))s "
                + "(采样率 ≈\(Int(avgRate)) Hz)")

            let teacherFine = buildSpectralFeatures(samples: teacherPCM.samples, sampleRate: teacherPCM.sampleRate)
            let practiceFine = buildSpectralFeatures(samples: practicePCM.samples, sampleRate: practicePCM.sampleRate)
            guard teacherFine.count > 10, practiceFine.count > 10 else {
                print("⚠️ 频谱特征太短，跳过对齐")
                return nil
            }

            let teacherCoarse = downsampleFeatures(teacherFine, stride: coarseFeatureStride)
            let practiceCoarse = downsampleFeatures(practiceFine, stride: coarseFeatureStride)
            print("📊 频谱特征: 细搜老师 \(teacherFine.count) 帧, 练习 \(practiceFine.count) 帧 "
                + "(\(String(format:"%.3f", teacherFine.stepSec))s/帧)")
            print("📊 粗搜索: 老师 \(teacherCoarse.count) 帧, 练习 \(practiceCoarse.count) 帧 "
                + "(\(String(format:"%.3f", teacherCoarse.stepSec))s/帧)")

            guard let coarse = alignSpectralFeatures(
                teacher: teacherCoarse,
                practice: practiceCoarse,
                searchRangeSec: maxSearchSeconds,
                centerLag: 0,
                label: "粗搜索") else {
                print("⚠️ 粗搜索没有有效 Chroma/MFCC 候选，跳过对齐")
                return nil
            }

            let coarseOffsetSec = -Double(coarse.bestLag) * teacherCoarse.stepSec
            let coarseSummary = formatTopCandidates(scores: coarse.scores,
                                                     lagMin: coarse.lagMin,
                                                     stepSec: teacherCoarse.stepSec)
            print("📍 粗搜索结果: lag=\(coarse.bestLag) → offset=\(String(format:"%+.2f", coarseOffsetSec))s  "
                + "score=\(String(format:"%.4f", coarse.bestScore))")
            print("   粗搜索候选: \(coarseSummary)")

            let fineCenterLag = Int((Double(coarse.bestLag) * teacherCoarse.stepSec / teacherFine.stepSec).rounded())
            print("📊 细搜索: center=\(fineCenterLag) (\(String(format:"%+.2f", coarseOffsetSec))s), "
                + "range=±\(String(format:"%.1f", spectralFineSearchSec))s")

            guard let fine = alignSpectralFeatures(
                teacher: teacherFine,
                practice: practiceFine,
                searchRangeSec: spectralFineSearchSec,
                centerLag: fineCenterLag,
                label: "细搜索") else {
                print("⚠️ 细搜索没有有效 Chroma/MFCC 候选，跳过对齐")
                return nil
            }

            let fineScores = fine.scores

            let offsetSeconds = -Double(fine.bestLag) * teacherFine.stepSec
            let fineSummary = formatTopCandidates(scores: fineScores,
                                                   lagMin: fine.lagMin,
                                                   stepSec: teacherFine.stepSec)
            print("   细搜索候选: \(fineSummary)")

            // ── 置信度（Z-score 归一化到 [0, 1]） ──────────────
            let confidence: Double
            let validFineScores = fineScores.filter { $0.isFinite }
            if validFineScores.count > 1 {
                var mean: Float = 0
                vDSP_meanv(validFineScores, 1, &mean, vDSP_Length(validFineScores.count))
                let centered = validFineScores.map { $0 - mean }
                var sq = [Float](repeating: 0, count: validFineScores.count)
                vDSP_vsq(centered, 1, &sq, 1, vDSP_Length(validFineScores.count))
                var variance: Float = 0
                vDSP_meanv(sq, 1, &variance, vDSP_Length(sq.count))
                let stddev = sqrt(variance)
                let zscore = stddev > 0 ? Double((fine.bestScore - mean) / stddev) : 0
                confidence = min(1.0, max(0.0, zscore / 6.0))
                print("📈 细搜索结果: lag=\(fine.bestLag) → offset=\(String(format:"%+.3f", offsetSeconds))s  "
                    + "score=\(String(format:"%.4f", fine.bestScore))  "
                    + "zscore=\(String(format:"%.1f", zscore))  "
                    + "confidence=\(Int(confidence * 100))%")
            } else {
                confidence = 0
                print("⚠️ 细搜索帧数不足")
            }

            let result = AudioAlignmentResult(offsetSeconds: offsetSeconds, confidence: confidence)
            print("✅ 对齐完成: offset=\(String(format: "%.3f", offsetSeconds))s  "
                + "置信度=\(Int(confidence * 100))%")
            print("   \(result.descriptionText)")
            return result

        } catch {
            print("❌ 音频对齐失败: \(error.localizedDescription)")
            return nil
        }
    }

    // MARK: - PCM 提取 + 降采样

    /// 返回 (单声道 PCM 样本, 实际采样率)
    /// 最多读取 maxAnalysisSeconds 秒，防止超长视频 OOM
    private func extractPCM(from url: URL) async throws -> (samples: [Float], sampleRate: Double) {
        let asset = AVURLAsset(url: url)
        guard let audioTrack = try await asset.loadTracks(withMediaType: .audio).first else {
            throw NSError(domain: "AudioAlignment", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "视频无音频轨道"])
        }

        let formatDescs = try await audioTrack.load(.formatDescriptions)
        let srcRate: Double = {
            guard let desc = formatDescs.first else { return 44100 }
            return CMAudioFormatDescriptionGetStreamBasicDescription(desc)?.pointee.mSampleRate ?? 44100
        }()

        // 最多读取 maxAnalysisSeconds 秒的原始样本
        let maxRawSamples = Int(srcRate * maxAnalysisSeconds)

        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: [
            AVFormatIDKey:               kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey:      32,
            AVLinearPCMIsFloatKey:       true,
            AVLinearPCMIsBigEndianKey:   false,
            AVLinearPCMIsNonInterleaved: false,
            AVNumberOfChannelsKey:       1
        ])
        guard reader.canAdd(output) else {
            throw NSError(domain: "AudioAlignment", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "无法添加音频读取输出"])
        }
        reader.add(output)
        guard reader.startReading() else {
            throw reader.error ?? NSError(domain: "AudioAlignment", code: 3,
                                          userInfo: [NSLocalizedDescriptionKey: "音频读取启动失败"])
        }

        var raw: [Float] = []
        raw.reserveCapacity(min(maxRawSamples, Int(srcRate) * 60))

        while reader.status == .reading, raw.count < maxRawSamples {
            guard let sb  = output.copyNextSampleBuffer(),
                  let bb  = CMSampleBufferGetDataBuffer(sb) else { break }
            let byteLen    = CMBlockBufferGetDataLength(bb)
            let totalCount = byteLen / MemoryLayout<Float>.size
            let spaceLeft  = maxRawSamples - raw.count
            let readCount  = min(totalCount, spaceLeft)
            guard readCount > 0 else { continue }
            var chunk      = [Float](repeating: 0, count: readCount)
            let copyStatus = chunk.withUnsafeMutableBytes { dst -> OSStatus in
                guard let baseAddress = dst.baseAddress else { return kCMBlockBufferBadPointerParameterErr }
                return CMBlockBufferCopyDataBytes(
                    bb,
                    atOffset: 0,
                    dataLength: readCount * MemoryLayout<Float>.size,
                    destination: baseAddress
                )
            }
            guard copyStatus == kCMBlockBufferNoErr else {
                throw NSError(domain: "AudioAlignment", code: 4,
                              userInfo: [NSLocalizedDescriptionKey: "音频 PCM 拷贝失败: \(copyStatus)"])
            }
            raw.append(contentsOf: chunk)
        }

        if reader.status == .failed {
            throw reader.error ?? NSError(domain: "AudioAlignment", code: 5,
                                          userInfo: [NSLocalizedDescriptionKey: "音频读取失败"])
        }
        reader.cancelReading()

        guard !raw.isEmpty else { return ([], srcRate) }
        logSampleDiagnostics(label: "raw \(url.lastPathComponent)", samples: raw)

        // 先用盒式滤波做抗混叠整数抽取，再线性重采样到固定 8000 Hz。
        // 固定时间网格很重要：teacher/practice 原始采样率不同的时候，特征帧不能按不同 hop 秒数硬比。
        let decimationRatio = max(1, Int(floor(srcRate / targetSampleRate)))
        let decimated: [Float]
        let decimatedRate: Double
        if decimationRatio > 1, raw.count >= decimationRatio {
            var boxFilter = [Float](repeating: 1.0 / Float(decimationRatio), count: decimationRatio)
            let outLen = (raw.count - decimationRatio) / decimationRatio + 1
            var output = [Float](repeating: 0, count: outLen)
            vDSP_desamp(raw, vDSP_Stride(decimationRatio), &boxFilter, &output,
                        vDSP_Length(outLen), vDSP_Length(decimationRatio))
            decimated = output
            decimatedRate = srcRate / Double(decimationRatio)
        } else {
            decimated = raw
            decimatedRate = srcRate
        }

        let resampled = resampleLinear(samples: decimated,
                                       fromRate: decimatedRate,
                                       toRate: targetSampleRate)
        logSampleDiagnostics(label: "resampled \(url.lastPathComponent)", samples: resampled)

        print("📉 重采样: \(Int(srcRate)) Hz → \(Int(targetSampleRate)) Hz, "
            + "decimate=\(decimationRatio), \(raw.count) → \(resampled.count) 样本 "
            + "(\(String(format:"%.1f", Double(resampled.count) / targetSampleRate))s)")

        return (resampled, targetSampleRate)
    }

    private func resampleLinear(samples: [Float], fromRate: Double, toRate: Double) -> [Float] {
        guard samples.count > 1, fromRate > 0, toRate > 0 else { return samples }
        guard abs(fromRate - toRate) > 0.5 else { return samples }

        let duration = Double(samples.count - 1) / fromRate
        let outCount = max(1, Int((duration * toRate).rounded()) + 1)
        var output = [Float](repeating: 0, count: outCount)
        let positionScale = fromRate / toRate

        for i in 0 ..< outCount {
            let sourcePosition = Double(i) * positionScale
            let left = min(samples.count - 1, Int(sourcePosition))
            let right = min(samples.count - 1, left + 1)
            let fraction = Float(sourcePosition - Double(left))
            output[i] = samples[left] + (samples[right] - samples[left]) * fraction
        }

        return output
    }

    // MARK: - Chroma / MFCC 特征

    private func buildSpectralFeatures(samples: [Float], sampleRate: Double) -> SpectralFeatures {
        guard samples.count >= spectralFrameLen else {
            return SpectralFeatures(chroma: [], mfcc: [], onset: [], stepSec: Double(spectralHopLen) / sampleRate)
        }

        let fftSize = spectralFrameLen
        let halfBins = fftSize / 2
        let log2n = vDSP_Length(log2(Double(fftSize)).rounded())
        guard let fftSetup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2)) else {
            return SpectralFeatures(chroma: [], mfcc: [], onset: [], stepSec: Double(spectralHopLen) / sampleRate)
        }
        defer { vDSP_destroy_fftsetup(fftSetup) }

        var window = [Float](repeating: 0, count: fftSize)
        vDSP_hann_window(&window, vDSP_Length(fftSize), Int32(vDSP_HANN_NORM))

        let melFilters = makeMelFilterBank(fftSize: fftSize, sampleRate: sampleRate, filterCount: 26)
        let chromaMap = makeChromaBinMap(fftSize: fftSize, sampleRate: sampleRate)
        let frameCount = (samples.count - fftSize) / spectralHopLen + 1

        var chromaFrames: [[Float]] = []
        var mfccFrames: [[Float]] = []
        var onset: [Float] = []
        chromaFrames.reserveCapacity(frameCount)
        mfccFrames.reserveCapacity(frameCount)
        onset.reserveCapacity(frameCount)

        var nonFiniteFrameCount = 0
        var nonFinitePowerCount = 0
        var nonFiniteChromaCount = 0
        var nonFiniteMFCCCount = 0
        var nonFiniteOnsetRawCount = 0
        var firstNonFiniteDetail: String?

        for frameIndex in 0 ..< frameCount {
            let start = frameIndex * spectralHopLen
            var frame = Array(samples[start ..< start + fftSize])
            vDSP_vmul(frame, 1, window, 1, &frame, 1, vDSP_Length(fftSize))

            if !allFinite(frame) {
                nonFiniteFrameCount += 1
                if firstNonFiniteDetail == nil {
                    firstNonFiniteDetail = "frame=\(frameIndex), stage=windowedPCM"
                }
            }

            let power = powerSpectrum(frame: frame, fftSetup: fftSetup, log2n: log2n)
            if !allFinite(power) {
                nonFinitePowerCount += 1
                if firstNonFiniteDetail == nil {
                    firstNonFiniteDetail = "frame=\(frameIndex), stage=powerSpectrum"
                }
            }

            let chroma = normalizedVector(buildChroma(power: power, chromaMap: chromaMap))
            if !allFinite(chroma) {
                nonFiniteChromaCount += 1
                if firstNonFiniteDetail == nil {
                    firstNonFiniteDetail = "frame=\(frameIndex), stage=chroma"
                }
            }
            chromaFrames.append(chroma)

            let mfcc = normalizedVector(buildMFCC(power: power, melFilters: melFilters))
            if !allFinite(mfcc) {
                nonFiniteMFCCCount += 1
                if firstNonFiniteDetail == nil {
                    firstNonFiniteDetail = "frame=\(frameIndex), stage=mfcc"
                }
            }
            mfccFrames.append(mfcc)

            var rms: Float = 0
            vDSP_rmsqv(frame, 1, &rms, vDSP_Length(frame.count))
            let onsetValue = log(max(rms, 1e-6))
            if !onsetValue.isFinite {
                nonFiniteOnsetRawCount += 1
                if firstNonFiniteDetail == nil {
                    firstNonFiniteDetail = "frame=\(frameIndex), stage=onsetRaw, rms=\(rms)"
                }
            }
            onset.append(onsetValue)
        }

        onset = normalizedSequence(onset)
        let nonFiniteOnsetNormalizedCount = onset.reduce(0) { $0 + ($1.isFinite ? 0 : 1) }
        print("🎼 特征提取: frames=\(frameCount), fft=\(fftSize), bins=\(halfBins + 1), "
            + "chroma=12, mfcc=13")
        print("🧪 特征诊断: pcmFrame非有限=\(nonFiniteFrameCount), power非有限=\(nonFinitePowerCount), "
            + "chroma非有限=\(nonFiniteChromaCount), mfcc非有限=\(nonFiniteMFCCCount), "
            + "onsetRaw非有限=\(nonFiniteOnsetRawCount), onsetNorm非有限=\(nonFiniteOnsetNormalizedCount), "
            + "首个=\(firstNonFiniteDetail ?? "无")")

        return SpectralFeatures(
            chroma: chromaFrames,
            mfcc: mfccFrames,
            onset: onset,
            stepSec: Double(spectralHopLen) / sampleRate
        )
    }

    private func powerSpectrum(frame: [Float],
                               fftSetup: FFTSetup,
                               log2n: vDSP_Length) -> [Float] {
        let fftSize = frame.count
        let halfBins = fftSize / 2
        var input = frame
        var real = [Float](repeating: 0, count: halfBins)
        var imag = [Float](repeating: 0, count: halfBins)

        input.withUnsafeMutableBufferPointer { inputPtr in
            real.withUnsafeMutableBufferPointer { realPtr in
                imag.withUnsafeMutableBufferPointer { imagPtr in
                    var split = DSPSplitComplex(realp: realPtr.baseAddress!,
                                                imagp: imagPtr.baseAddress!)
                    inputPtr.baseAddress!.withMemoryRebound(to: DSPComplex.self,
                                                            capacity: halfBins) { complexPtr in
                        vDSP_ctoz(complexPtr, 2, &split, 1, vDSP_Length(halfBins))
                    }
                    vDSP_fft_zrip(fftSetup, &split, 1, log2n, FFTDirection(FFT_FORWARD))
                }
            }
        }

        var power = [Float](repeating: 0, count: halfBins + 1)
        power[0] = real[0] * real[0]
        power[halfBins] = imag[0] * imag[0]
        if halfBins > 1 {
            for bin in 1 ..< halfBins {
                power[bin] = real[bin] * real[bin] + imag[bin] * imag[bin]
            }
        }
        return power
    }

    private func buildChroma(power: [Float], chromaMap: [(pitchClass: Int, weight: Float)]) -> [Float] {
        var chroma = [Float](repeating: 0, count: 12)
        for bin in 0 ..< min(power.count, chromaMap.count) {
            let mapped = chromaMap[bin]
            guard mapped.pitchClass >= 0 else { continue }
            let compressedPower = Float(log1p(Double(max(power[bin], 0))))
            chroma[mapped.pitchClass] += compressedPower * mapped.weight
        }
        return chroma
    }

    private func buildMFCC(power: [Float], melFilters: [[Float]]) -> [Float] {
        let filterCount = melFilters.count
        guard filterCount > 0 else { return [] }

        var logMel = [Float](repeating: 0, count: filterCount)
        for i in 0 ..< filterCount {
            let filter = melFilters[i]
            let limit = min(power.count, filter.count)
            var energy: Float = 0
            for bin in 0 ..< limit {
                energy += power[bin] * filter[bin]
            }
            logMel[i] = log(max(energy, 1e-8))
        }

        // DCT-II，丢掉 c0，保留 13 维。c0 更多反映总能量，已由 onset 单独建模。
        var mfcc = [Float](repeating: 0, count: 13)
        for k in 1 ... 13 {
            var sum = 0.0
            for n in 0 ..< filterCount {
                let angle = Double.pi * Double(k) * (Double(n) + 0.5) / Double(filterCount)
                sum += Double(logMel[n]) * cos(angle)
            }
            mfcc[k - 1] = Float(sum)
        }
        return mfcc
    }

    private func makeChromaBinMap(fftSize: Int, sampleRate: Double) -> [(pitchClass: Int, weight: Float)] {
        let halfBins = fftSize / 2
        return (0 ... halfBins).map { bin in
            let frequency = Double(bin) * sampleRate / Double(fftSize)
            guard frequency >= 80, frequency <= min(3500, sampleRate / 2) else {
                return (-1, 0)
            }
            let midi = 69 + 12 * log2(frequency / 440.0)
            let pitchClass = ((Int(midi.rounded()) % 12) + 12) % 12
            return (pitchClass, 1)
        }
    }

    private func makeMelFilterBank(fftSize: Int,
                                   sampleRate: Double,
                                   filterCount: Int) -> [[Float]] {
        let halfBins = fftSize / 2
        let minHz = 80.0
        let maxHz = min(3800.0, sampleRate / 2)
        let minMel = hzToMel(minHz)
        let maxMel = hzToMel(maxHz)
        let melPoints = (0 ..< filterCount + 2).map { i in
            minMel + (maxMel - minMel) * Double(i) / Double(filterCount + 1)
        }
        let hzPoints = melPoints.map(melToHz)

        var filters: [[Float]] = []
        filters.reserveCapacity(filterCount)
        for filterIndex in 0 ..< filterCount {
            let left = hzPoints[filterIndex]
            let center = hzPoints[filterIndex + 1]
            let right = hzPoints[filterIndex + 2]
            var filter = [Float](repeating: 0, count: halfBins + 1)

            for bin in 0 ... halfBins {
                let frequency = Double(bin) * sampleRate / Double(fftSize)
                let weight: Double
                if frequency <= left || frequency >= right {
                    weight = 0
                } else if frequency <= center {
                    weight = (frequency - left) / max(center - left, 1e-9)
                } else {
                    weight = (right - frequency) / max(right - center, 1e-9)
                }
                filter[bin] = Float(max(0, weight))
            }
            filters.append(filter)
        }
        return filters
    }

    private func hzToMel(_ hz: Double) -> Double {
        2595.0 * log10(1.0 + hz / 700.0)
    }

    private func melToHz(_ mel: Double) -> Double {
        700.0 * (pow(10.0, mel / 2595.0) - 1.0)
    }

    private func normalizedVector(_ values: [Float]) -> [Float] {
        var sumSquares: Float = 0
        vDSP_svesq(values, 1, &sumSquares, vDSP_Length(values.count))
        guard sumSquares > 1e-9 else { return values }
        var scale = 1.0 / sqrt(sumSquares)
        var result = [Float](repeating: 0, count: values.count)
        vDSP_vsmul(values, 1, &scale, &result, 1, vDSP_Length(values.count))
        return result
    }

    private func normalizedSequence(_ values: [Float]) -> [Float] {
        guard !values.isEmpty else { return [] }
        var mean: Float = 0
        vDSP_meanv(values, 1, &mean, vDSP_Length(values.count))
        var negMean = -mean
        var centered = [Float](repeating: 0, count: values.count)
        vDSP_vsadd(values, 1, &negMean, &centered, 1, vDSP_Length(values.count))

        var rms: Float = 0
        vDSP_rmsqv(centered, 1, &rms, vDSP_Length(centered.count))
        guard rms > 1e-6 else { return centered }
        var invRms = 1.0 / rms
        var normalized = [Float](repeating: 0, count: centered.count)
        vDSP_vsmul(centered, 1, &invRms, &normalized, 1, vDSP_Length(centered.count))
        return normalized
    }

    private func downsampleFeatures(_ features: SpectralFeatures, stride: Int) -> SpectralFeatures {
        guard stride > 1, features.count > 0 else { return features }

        var chroma: [[Float]] = []
        var mfcc: [[Float]] = []
        var onset: [Float] = []

        var start = 0
        while start < features.count {
            let end = min(features.count, start + stride)
            chroma.append(averageNormalizedVectors(Array(features.chroma[start ..< end])))
            mfcc.append(averageNormalizedVectors(Array(features.mfcc[start ..< end])))
            let onsetMean = features.onset[start ..< end].reduce(0, +) / Float(end - start)
            onset.append(onsetMean)
            start += stride
        }

        return SpectralFeatures(
            chroma: chroma,
            mfcc: mfcc,
            onset: normalizedSequence(onset),
            stepSec: features.stepSec * Double(stride)
        )
    }

    private func averageNormalizedVectors(_ vectors: [[Float]]) -> [Float] {
        guard let first = vectors.first else { return [] }
        var result = [Float](repeating: 0, count: first.count)
        for vector in vectors {
            for i in 0 ..< min(result.count, vector.count) {
                result[i] += vector[i]
            }
        }
        let divisor = Float(max(1, vectors.count))
        var inv = 1.0 / divisor
        vDSP_vsmul(result, 1, &inv, &result, 1, vDSP_Length(result.count))
        return normalizedVector(result)
    }

    // MARK: - 融合特征搜索

    private func alignSpectralFeatures(teacher: SpectralFeatures,
                                       practice: SpectralFeatures,
                                       searchRangeSec: Double,
                                       centerLag: Int,
                                       label: String) -> (bestLag: Int, bestScore: Float, scores: [Float], lagMin: Int, validCount: Int)? {
        let nA = teacher.count
        let nB = practice.count
        let stepSec = teacher.stepSec
        let halfRange = max(1, Int((searchRangeSec / stepSec).rounded()))
        let minOverlap = minimumOverlapFrames(nA: nA, nB: nB, stepSec: stepSec)

        let lagMin = max(-(nB - 1), centerLag - halfRange)
        let lagMax = min(nA - 1, centerLag + halfRange)
        guard lagMin <= lagMax else {
            print("🧪 \(label)诊断: lag范围为空, nA=\(nA), nB=\(nB), center=\(centerLag), "
                + "halfRange=\(halfRange), lagMin=\(lagMin), lagMax=\(lagMax)")
            return nil
        }

        let numLags = lagMax - lagMin + 1
        var scores = [Float](repeating: .nan, count: numLags)
        var validCount = 0
        var overlapOKCount = 0
        var overlapRejectedCount = 0
        var nonFiniteScoreCount = 0
        var firstNonFiniteScoreDetail: String?

        for idx in 0 ..< numLags {
            let lag = lagMin + idx
            let aStart = max(0, lag)
            let bStart = max(0, -lag)
            let overlap = min(nA - aStart, nB - bStart)
            guard overlap >= minOverlap else {
                overlapRejectedCount += 1
                continue
            }
            overlapOKCount += 1

            var total: Float = 0
            for i in 0 ..< overlap {
                let ti = aStart + i
                let pi = bStart + i
                let chromaScore = dot(teacher.chroma[ti], practice.chroma[pi])
                let mfccScore = dot(teacher.mfcc[ti], practice.mfcc[pi])
                let onsetScore = teacher.onset[ti] * practice.onset[pi]
                if firstNonFiniteScoreDetail == nil,
                   !chromaScore.isFinite || !mfccScore.isFinite || !onsetScore.isFinite {
                    firstNonFiniteScoreDetail = "lag=\(lag), overlapIndex=\(i), teacherFrame=\(ti), practiceFrame=\(pi), "
                        + "chroma=\(chromaScore), mfcc=\(mfccScore), onset=\(onsetScore), "
                        + "teacherOnset=\(teacher.onset[ti]), practiceOnset=\(practice.onset[pi]), "
                        + "teacherChromaFinite=\(allFinite(teacher.chroma[ti])), practiceChromaFinite=\(allFinite(practice.chroma[pi])), "
                        + "teacherMFCCFinite=\(allFinite(teacher.mfcc[ti])), practiceMFCCFinite=\(allFinite(practice.mfcc[pi]))"
                }
                total += 0.58 * chromaScore + 0.32 * mfccScore + 0.10 * onsetScore
            }
            let score = total / Float(overlap)
            guard score.isFinite else {
                nonFiniteScoreCount += 1
                if firstNonFiniteScoreDetail == nil {
                    firstNonFiniteScoreDetail = "lag=\(lag), score=\(score), total=\(total), overlap=\(overlap)"
                }
                continue
            }
            scores[idx] = score
            validCount += 1
        }

        print("🧪 \(label)诊断: lagRange=\(lagMin)...\(lagMax), totalLag=\(numLags), "
            + "minOverlap=\(minOverlap), overlapOK=\(overlapOKCount), "
            + "overlap不足=\(overlapRejectedCount), finiteScore=\(validCount), "
            + "非有限score=\(nonFiniteScoreCount), 首个非有限=\(firstNonFiniteScoreDetail ?? "无")")

        var bestScore: Float = -.greatestFiniteMagnitude
        var bestIdx: Int?
        for (idx, score) in scores.enumerated() where score.isFinite && score > bestScore {
            bestScore = score
            bestIdx = idx
        }
        guard let bestIdx else {
            print("🧪 \(label)诊断: 无 bestIdx。请看上面的 finiteScore/非有限score/overlap 统计。")
            return nil
        }
        return (lagMin + bestIdx, bestScore, scores, lagMin, validCount)
    }

    private func dot(_ a: [Float], _ b: [Float]) -> Float {
        let count = min(a.count, b.count)
        guard count > 0 else { return 0 }
        var result: Float = 0
        vDSP_dotpr(a, 1, b, 1, &result, vDSP_Length(count))
        return result
    }

    private func allFinite(_ values: [Float]) -> Bool {
        values.allSatisfy { $0.isFinite }
    }

    private func logSampleDiagnostics(label: String, samples: [Float]) {
        let nonFinite = samples.reduce(0) { $0 + ($1.isFinite ? 0 : 1) }
        guard nonFinite > 0 else {
            print("🧪 PCM诊断 \(label): samples=\(samples.count), 非有限=0")
            return
        }

        let first = samples.firstIndex { !$0.isFinite } ?? -1
        print("🧪 PCM诊断 \(label): samples=\(samples.count), 非有限=\(nonFinite), "
            + "首个index=\(first), value=\(first >= 0 ? String(describing: samples[first]) : "n/a")")
    }

    /// 要求候选 lag 至少有足够长的有效重叠，避免接近视频边界的几帧虚假峰值胜出。
    private func minimumOverlapFrames(nA: Int, nB: Int, stepSec: Double) -> Int {
        let shorterDuration = Double(min(nA, nB)) * stepSec
        let requiredSeconds = min(8.0, max(2.0, shorterDuration * 0.25))
        return max(5, Int((requiredSeconds / stepSec).rounded()))
    }

    private func formatTopCandidates(scores: [Float], lagMin: Int, stepSec: Double) -> String {
        let top = scores.enumerated()
            .filter { $0.element.isFinite }
            .sorted { $0.element > $1.element }
            .prefix(5)

        guard !top.isEmpty else { return "无有效候选" }
        return top.map { idx, score in
            let lag = lagMin + idx
            let offset = -Double(lag) * stepSec
            return "lag=\(lag), offset=\(String(format:"%+.2f", offset))s, score=\(String(format:"%.3f", score))"
        }.joined(separator: " | ")
    }
}
