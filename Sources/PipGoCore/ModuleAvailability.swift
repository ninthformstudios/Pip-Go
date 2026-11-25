import Foundation

/// Evaluated before constructing a destination. Service views request and check
/// user permission separately, only when the wearer chooses a reading/action.
protocol ModuleResolving {
    func resolve(_ module: TerminalModule) -> ModuleAvailability
}

enum ModuleAvailability: Equatable {
    case ready(ModuleRoute)
    case unavailable(String)
}

struct PublicWatchIntegration: ModuleResolving {
    let healthEnabled: Bool
    let weatherEnabled: Bool

    func resolve(_ module: TerminalModule) -> ModuleAvailability {
        guard module.type != .unavailable, let route = module.route else {
            return .unavailable(module.explanation)
        }
        switch route {
        case .workouts, .heart, .sleep, .mind, .noise, .cycle, .vitals:
            if !healthEnabled { return .unavailable("In-app readings require the optional Health build. Open the Apple app from your watch’s app list.") }
        case .weather:
            if !weatherEnabled { return .unavailable("WeatherKit is disabled in this build. Open Weather from your watch’s app list.") }
        default: break
        }
        return .ready(route)
    }
}
