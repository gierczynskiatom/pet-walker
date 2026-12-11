import CoreAudio

/// Looks for active input streams without opening an audio device.
enum MicMonitor {
    private static let system = AudioObjectID(kAudioObjectSystemObject)

    static func inputIsRunning() -> Bool {
        if #available(macOS 14.2, *),
           let processes = objects(on: system, selector: kAudioHardwarePropertyProcessObjectList) {
            return processes.contains {
                property(on: $0, selector: kAudioProcessPropertyIsRunningInput) == 1
            }
        }

        guard let input = property(on: system, selector: kAudioHardwarePropertyDefaultInputDevice),
              input != kAudioObjectUnknown else { return false }
        if let running = property(on: input, selector: kAudioDevicePropertyDeviceIsRunningSomewhere,
                                  scope: kAudioObjectPropertyScopeInput) {
            return running != 0
        }
        // A global device flag can reflect output playback on a duplex device.
        return objects(on: input, selector: kAudioDevicePropertyStreams, scope: kAudioObjectPropertyScopeOutput)?.isEmpty == true
            && property(on: input, selector: kAudioDevicePropertyDeviceIsRunningSomewhere) == 1
    }

    private static func property(
        on object: AudioObjectID, selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) -> UInt32? {
        var address = AudioObjectPropertyAddress(
            mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain
        )
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr else {
            return nil
        }
        return value
    }

    private static func objects(
        on object: AudioObjectID, selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) -> [AudioObjectID]? {
        var address = AudioObjectPropertyAddress(
            mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &address, 0, nil, &size) == noErr else { return nil }
        let stride = MemoryLayout<AudioObjectID>.stride
        guard size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / stride)
        let status = ids.withUnsafeMutableBytes {
            AudioObjectGetPropertyData(object, &address, 0, nil, &size, $0.baseAddress!)
        }
        return status == noErr ? Array(ids.prefix(Int(size) / stride)) : nil
    }
}
