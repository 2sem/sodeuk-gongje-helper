import ProjectDescription

let bundlePrefix = "com.2sem.taxgongjehelper"
let deploymentTargets: DeploymentTargets = .iOS("17.0")

let baseSettings: SettingsDictionary = [
    "SWIFT_VERSION": "5.0",
    "MARKETING_VERSION": "1.0.0",
    "CURRENT_PROJECT_VERSION": "1",
]

func framework(
    _ name: String,
    dependencies: [TargetDependency] = [],
    resources: ResourceFileElements? = nil
) -> Target {
    .target(
        name: name,
        destinations: .iOS,
        product: .framework,
        bundleId: "\(bundlePrefix).\(name.lowercased())",
        deploymentTargets: deploymentTargets,
        sources: ["Sources/\(name)/**"],
        resources: resources,
        dependencies: dependencies,
        settings: .settings(base: baseSettings)
    )
}

func unitTests(_ name: String, testing target: String) -> Target {
    .target(
        name: name,
        destinations: .iOS,
        product: .unitTests,
        bundleId: "\(bundlePrefix).\(name.lowercased())",
        deploymentTargets: deploymentTargets,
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
                "CFBundleDevelopmentRegion": "ko",
                "UILaunchScreen": ["UIColorName": "LaunchBackground"],
                "UISupportedInterfaceOrientations": ["UIInterfaceOrientationPortrait"],
                "ITSAppUsesNonExemptEncryption": false,
                "SUPABASE_URL": "$(SUPABASE_URL)",
                "SUPABASE_ANON_KEY": "$(SUPABASE_ANON_KEY)",
            ]),
            sources: ["Sources/App/**"],
            resources: ["Resources/App/**"],
            dependencies: [
                .target(name: "Presentation"),
                .target(name: "Data"),
                .target(name: "Domain"),
            ]
        ),
        framework("Domain"),
        framework(
            "Data",
            dependencies: [
                .target(name: "Domain"),
                .external(name: "Supabase"),
            ]
        ),
        framework("Presentation", dependencies: [.target(name: "Domain")]),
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
    ]
)
