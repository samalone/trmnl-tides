import Foundation

public enum ResourceManager {
    public static func getResourcesDirectoryPath() -> String {
        #if os(macOS)
        if let resourceURL = Bundle.module.resourceURL?.appendingPathComponent("Resources") {
            return resourceURL.path
        }
        #endif
        
        // Check common paths in order of preference
        let possiblePaths = [
            "Sources/App/Resources",         // Development - relative to working directory
            "Resources",                     // Production - relative to working directory
            "/app/trmnl-tides_App.bundle/Resources",                   // Docker, Swift 6.4+ (swift-build)
            "/app/trmnl-tides_App.resources/Resources",                // Docker, Swift ≤ 6.3
            "../Resources",                  // One directory up
            "./Resources"                    // Explicit current directory
        ]
        
        for path in possiblePaths {
            if FileManager.default.fileExists(atPath: path) {
                return path
            }
        }
        
        // Last resort - return a default path and log a warning
        print("WARNING: Could not find resources directory. Using 'Resources' as fallback.")
        return "Resources"
    }
    
    /// Get the URL for a resource file in the bundle
    /// - Parameter name: Name of the resource file
    /// - Parameter fileExtension: Extension of the resource file
    /// - Returns: URL to the resource file
    public static func getResourceURL(name: String, fileExtension: String) -> URL? {
        return Bundle.module.url(forResource: name, withExtension: fileExtension)
    }
    
    /// Load the contents of a resource file as Data
    /// - Parameter name: Name of the resource file
    /// - Parameter fileExtension: Extension of the resource file
    /// - Returns: Contents of the resource file as Data
    public static func loadResourceData(name: String, fileExtension: String) throws -> Data {
        guard let resourceURL = getResourceURL(name: name, fileExtension: fileExtension) else {
            throw ResourceError.fileNotFound(name: name, extension: fileExtension)
        }
        
        return try Data(contentsOf: resourceURL)
    }
    
    /// Load the contents of a resource file as a String
    /// - Parameter name: Name of the resource file
    /// - Parameter fileExtension: Extension of the resource file
    /// - Returns: Contents of the resource file as a String
    public static func loadResourceString(name: String, fileExtension: String) throws -> String {
        let data = try loadResourceData(name: name, fileExtension: fileExtension)
        guard let string = String(data: data, encoding: .utf8) else {
            throw ResourceError.stringDecodingFailed(name: name, extension: fileExtension)
        }
        return string
    }
    
    /// Errors that can occur when loading resources
    public enum ResourceError: Error {
        case fileNotFound(name: String, extension: String)
        case stringDecodingFailed(name: String, extension: String)
        case resourceDirectoryNotFound
    }
}
