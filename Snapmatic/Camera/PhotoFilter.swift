//
//  PhotoFilter.swift
//  Snapmatic
//

import CoreImage

struct FilterStep {
    let filterName: String
    let parameters: [String: Any]
}

/// The 17 filters of the in-game camera: colour grades, light effects and looks.
enum PhotoFilter: CaseIterable {
    case none, chrome, fade, instant, mono, noir, process, tonal, transfer, vivid, vividWarm
    case warm, cool, highContrast, washed, bloom, vignette

    var label: String {
        switch self {
        case .none: return "NONE"
        case .chrome: return "CHROME"
        case .fade: return "FADE"
        case .instant: return "INSTANT"
        case .mono: return "MONO"
        case .noir: return "NOIR"
        case .process: return "PROCESS"
        case .tonal: return "TONAL"
        case .transfer: return "TRANSFER"
        case .vivid: return "VIVID"
        case .vividWarm: return "VIVID WARM"
        case .warm: return "WARM"
        case .cool: return "COOL"
        case .highContrast: return "HIGH CONTRAST"
        case .washed: return "WASHED"
        case .bloom: return "BLOOM"
        case .vignette: return "VIGNETTE"
        }
    }

    var steps: [FilterStep] {
        switch self {
        case .none:
            return []
        case .chrome:
            return [.init(filterName: "CIPhotoEffectChrome", parameters: [:])]
        case .fade:
            return [.init(filterName: "CIPhotoEffectFade", parameters: [:])]
        case .instant:
            return [.init(filterName: "CIPhotoEffectInstant", parameters: [:])]
        case .mono:
            return [.init(filterName: "CIPhotoEffectMono", parameters: [:])]
        case .noir:
            return [.init(filterName: "CIPhotoEffectNoir", parameters: [:])]
        case .process:
            return [.init(filterName: "CIPhotoEffectProcess", parameters: [:])]
        case .tonal:
            return [.init(filterName: "CIPhotoEffectTonal", parameters: [:])]
        case .transfer:
            return [.init(filterName: "CIPhotoEffectTransfer", parameters: [:])]
        case .vivid:
            return [.init(filterName: "CIPhotoEffectVivid", parameters: [:])]
        case .vividWarm:
            return [.init(filterName: "CIPhotoEffectVividWarm", parameters: [:])]
        case .warm:
            return [.init(
                filterName: "CITemperatureAndTint",
                parameters: [
                    "inputNeutral": CIVector(x: 6500, y: 0),
                    "inputTargetNeutral": CIVector(x: 4700, y: 0),
                ]
            )]
        case .cool:
            return [.init(
                filterName: "CITemperatureAndTint",
                parameters: [
                    "inputNeutral": CIVector(x: 6500, y: 0),
                    "inputTargetNeutral": CIVector(x: 9000, y: 0),
                ]
            )]
        case .highContrast:
            return [.init(
                filterName: "CIColorControls",
                parameters: [
                    "inputSaturation": 1.3,
                    "inputContrast": 1.35,
                    "inputBrightness": 0.0,
                ]
            )]
        case .washed:
            return [.init(
                filterName: "CIColorControls",
                parameters: [
                    "inputSaturation": 0.6,
                    "inputContrast": 1.05,
                    "inputBrightness": 0.03,
                ]
            )]
        case .bloom:
            return [
                .init(
                    filterName: "CIBloom",
                    parameters: [
                        "inputRadius": 10.0,
                        "inputIntensity": 0.6,
                    ]
                )
            ]
        case .vignette:
            return [.init(
                filterName: "CIVignette",
                parameters: [
                    "inputIntensity": 0.9,
                    "inputRadius": 1.6,
                ]
            )]
        }
    }

    func apply(to image: CIImage) -> CIImage {
        var result = image
        for step in steps {
            guard let filter = CIFilter(name: step.filterName) else { continue }
            filter.setValue(result, forKey: kCIInputImageKey)
            for (key, value) in step.parameters {
                filter.setValue(value, forKey: key)
            }
            if let output = filter.outputImage {
                result = output
            }
        }
        return result
    }
}
