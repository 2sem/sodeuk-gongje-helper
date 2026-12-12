import ProjectDescription

let bundlePrefix = "com.2sem.taxgongjehelper"
let deploymentTargets: DeploymentTargets = .iOS("17.0")
let logicDeploymentTargets: DeploymentTargets = .multiplatform(iOS: "17.0", macOS: "14.0")

let baseSettings: SettingsDictionary = [
    "SWIFT_VERSION": "5.0",
    "MARKETING_VERSION": "1.0.0",
    "CURRENT_PROJECT_VERSION": "1",
]

func framework(
    _ name: String,
    destinations: Destinations = .iOS,
    dependencies: [TargetDependency] = [],
    resources: ResourceFileElements? = nil
) -> Target {
    .target(
        name: name,
        destinations: destinations,
        product: .framework,
        bundleId: "\(bundlePrefix).\(name.lowercased())",
        deploymentTargets: destinations.contains(.mac) ? logicDeploymentTargets : deploymentTargets,
        sources: ["Sources/\(name)/**"],
        resources: resources,
        dependencies: dependencies,
        settings: .settings(base: baseSettings)
    )
}

func unitTests(_ name: String, testing target: String) -> Target {
    .target(
        name: name,
        destinations: .iOS.union([.mac]),
        product: .unitTests,
        bundleId: "\(bundlePrefix).\(name.lowercased())",
        deploymentTargets: logicDeploymentTargets,
        sources: ["Tests/\(name)/**"],
        dependencies: [.target(name: target)],
        settings: .settings(base: baseSettings)
    )
}

let project = Project(
    name: "TaxGongjeHelper",
    options: .options(
        defaultKnownRegions: ["ko", "en"],
        developmentRegion: "ko"
    ),
    settings: .settings(
        base: baseSettings,
        configurations: [
            .debug(name: "Debug", xcconfig: "Configs/App.xcconfig"),
            .release(name: "Release", xcconfig: "Configs/App.xcconfig"),
        ]
    ),
    targets: [
        .target(
            name: "TaxGongjeHelper",
            destinations: [.iPhone],
            product: .app,
            bundleId: bundlePrefix,
            deploymentTargets: deploymentTargets,
            infoPlist: .extendingDefault(with: [
                "CFBundleDisplayName": "소득공제도우미",
                "CFBundleShortVersionString": "$(MARKETING_VERSION)",
                "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)",
                "CFBundleDevelopmentRegion": "ko",
                "UILaunchScreen": ["UIColorName": "LaunchBackground"],
                "UISupportedInterfaceOrientations": ["UIInterfaceOrientationPortrait"],
                "ITSAppUsesNonExemptEncryption": false,
                "SUPABASE_URL": "$(SUPABASE_URL)",
                "SUPABASE_ANON_KEY": "$(SUPABASE_ANON_KEY)",
                "GADApplicationIdentifier": "$(GAD_APP_ID)",
                "GADUnitIdentifiers": [
                    "native": "$(GAD_NATIVE_UNIT)",
                    "rewarded": "$(GAD_REWARDED_UNIT)",
                    "opening": "$(GAD_OPENING_UNIT)",
                ],
                "NSUserTrackingUsageDescription": "맞춤 광고를 보여드리는 데만 사용해요. 허용하지 않아도 앱의 모든 기능을 쓸 수 있어요.",
                "SKAdNetworkItems": [["SKAdNetworkIdentifier": "cstr6suwn9.skadnetwork"]],
            ]),
            sources: ["Sources/App/**"],
            resources: ["Resources/App/**"],
            dependencies: [
                .target(name: "Presentation"),
                .target(name: "Data"),
                .target(name: "Domain"),
                .target(name: "Ads"),
            ],
            settings: .settings(base: baseSettings.merging(["OTHER_LDFLAGS": "$(inherited) -ObjC"]) { $1 })
        ),
        framework("Domain", destinations: .iOS.union([.mac])),
        framework(
            "Data",
            destinations: .iOS.union([.mac]),
            dependencies: [
                .target(name: "Domain"),
                .external(name: "Supabase"),
            ]
        ),
        framework("Presentation", dependencies: [.target(name: "Domain")]),
        framework(
            "Ads",
            dependencies: [
                .target(name: "Presentation"),
                .external(name: "GADManager"),
            ]
        ),
        unitTests("DomainTests", testing: "Domain"),
        unitTests("DataTests", testing: "Data"),
    ],
    schemes: [
        .scheme(
            name: "TaxGongjeHelper",
            shared: true,
            buildAction: .buildAction(targets: ["TaxGongjeHelper"]),
            testAction: .targets(["DomainTests", "DataTests"]),
            runAction: .runAction(executable: "TaxGongjeHelper")
        ),
        .scheme(
            name: "UnitTests",
            shared: true,
            buildAction: .buildAction(targets: ["DomainTests", "DataTests"]),
            testAction: .targets(["DomainTests", "DataTests"])
        ),
    ]
)
