// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PetWalker",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "PetWalker", targets: ["PetWalker"])
    ],
    targets: [
        .target(name: "PetWalkerCore"),
        .executableTarget(
            name: "PetWalker",
            dependencies: ["PetWalkerCore"],
            resources: [.copy("Animations")],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "packaging/Info.plist",
                ]),
            ]
        ),
        .testTarget(
            name: "PetWalkerCoreTests",
            dependencies: ["PetWalkerCore"]
        ),
    ]
)
