import JWT
@testable import Passage
@testable import PassageOnlyForTest
import Queues
import Testing
import Vapor
import VaporTesting
import XCTQueues

@Suite(.tags(.integration, .login, .register, .resetPassword, .passwordless))
struct `Password Routes Integration Tests` {

    // MARK: - Helpers

    @Sendable private func configure(
        _ app: Application,
        routes: Passage.Configuration.Routes = .init(),
        restoration: Passage.Configuration.Restoration = .init(
            email: .init(codeLength: 6, codeExpiration: 600, maxAttempts: 3),
            phone: .init(codeLength: 6, codeExpiration: 600, maxAttempts: 3),
            useQueues: false
        )
    ) async throws {
        await app.jwt.keys.add(
            hmac: HMACKey(from: passageTestHMACSecret),
            digestAlgorithm: .sha256,
            kid: JWKIdentifier(string: "test-key")
        )

        app.queues.use(.asyncTest)

        let services = Passage.Services(
            store: Passage.OnlyForTest.InMemoryStore(),
            random: DefaultRandomGenerator(),
            emailDelivery: Passage.OnlyForTest.MockEmailDelivery(),
            phoneDelivery: Passage.OnlyForTest.MockPhoneDelivery(),
            federatedLogin: nil
        )

        let theme = Passage.Views.Theme(colors: .defaultLight)

        let views = Passage.Configuration.Views(
            register: .init(style: .minimalism, theme: theme, identifier: .email),
            login: .init(style: .minimalism, theme: theme, identifier: .email),
            passwordResetRequest: .init(style: .minimalism, theme: theme),
            passwordResetConfirm: .init(style: .minimalism, theme: theme),
            magicLinkRequest: .init(style: .minimalism, theme: theme)
        )

        let configuration = try Passage.Configuration(
            origin: URL(string: "http://localhost:8080")!,
            routes: routes,
            tokens: .init(
                issuer: "test-issuer",
                accessToken: .init(timeToLive: 3600),
                refreshToken: .init(timeToLive: 86400)
            ),
            jwt: .init(jwks: .init(json: "{\"keys\":[]}")),
            passwordless: .init(emailMagicLink: .email(useQueues: true)),
            verification: .init(
                email: .init(codeLength: 6, codeExpiration: 600, maxAttempts: 5),
                phone: .init(codeLength: 6, codeExpiration: 600, maxAttempts: 5),
                useQueues: false
            ),
            restoration: restoration,
            views: views
        )

        try await app.passage.configure(services: services, configuration: configuration)
    }

    private func routeTable(_ app: Application) -> Set<String> {
        Set(app.routes.all.map { route in
            "\(route.method.rawValue) \(route.path.map { "\($0)" }.joined(separator: "/"))"
        })
    }

    static let baselineRoutes: Set<String> = [
        "GET auth/email/verify",
        "GET auth/login",
        "GET auth/magic-link/email",
        "GET auth/magic-link/email/verify",
        "GET auth/password/reset/email",
        "GET auth/password/reset/email/verify",
        "GET auth/password/reset/phone",
        "GET auth/password/reset/phone/verify",
        "GET auth/register",
        "GET me",
        "POST auth/email/resend",
        "POST auth/email/verify",
        "POST auth/login",
        "POST auth/logout",
        "POST auth/magic-link/email",
        "POST auth/magic-link/email/resend",
        "POST auth/password/reset/email",
        "POST auth/password/reset/email/resend",
        "POST auth/password/reset/email/verify",
        "POST auth/password/reset/phone",
        "POST auth/password/reset/phone/resend",
        "POST auth/password/reset/phone/verify",
        "POST auth/phone/resend",
        "POST auth/phone/send-code",
        "POST auth/phone/verify",
        "POST auth/refresh-token",
        "POST auth/register",
        "POST auth/token/exchange",
    ]

    // MARK: - Default Baseline

    @Test
    func `Default configuration route table`() async throws {
        try await withApp(configure: { app in try await configure(app) }) { app in
            #expect(routeTable(app) == Self.baselineRoutes)
        }
    }

    // MARK: - Password Routes Off

    static let resetRoutes: Set<String> = [
        "GET auth/password/reset/email",
        "GET auth/password/reset/email/verify",
        "GET auth/password/reset/phone",
        "GET auth/password/reset/phone/verify",
        "POST auth/password/reset/email",
        "POST auth/password/reset/email/resend",
        "POST auth/password/reset/email/verify",
        "POST auth/password/reset/phone",
        "POST auth/password/reset/phone/resend",
        "POST auth/password/reset/phone/verify",
    ]

    static let emailResetRoutes: Set<String> = resetRoutes.filter { $0.contains("/email") }

    static let phoneResetRoutes: Set<String> = resetRoutes.filter { $0.contains("/phone") }

    static let accountPasswordRoutes: Set<String> = [
        "GET auth/login",
        "GET auth/register",
        "POST auth/login",
        "POST auth/register",
    ]

    @Test
    func `Disabling register, login and restoration removes password routes`() async throws {
        try await withApp(configure: { app in
            try await configure(
                app,
                routes: .init(register: nil, login: nil),
                restoration: .init(email: nil, phone: nil)
            )
        }) { app in
            let table = routeTable(app)

            #expect(table == Self.baselineRoutes.subtracting(Self.accountPasswordRoutes).subtracting(Self.resetRoutes))

            for route in Self.accountPasswordRoutes.union(Self.resetRoutes) {
                #expect(!table.contains(route))
            }

            let remaining: [String] = [
                "POST auth/magic-link/email",
                "POST auth/magic-link/email/resend",
                "GET auth/magic-link/email",
                "GET auth/magic-link/email/verify",
                "POST auth/logout",
                "GET me",
                "POST auth/refresh-token",
                "POST auth/email/resend",
                "POST auth/email/verify",
                "GET auth/email/verify",
                "POST auth/phone/send-code",
                "POST auth/phone/resend",
                "POST auth/phone/verify",
            ]
            for route in remaining {
                #expect(table.contains(route))
            }

            try await app.testing().test(.POST, "/auth/register", afterResponse: { res in
                #expect(res.status == .notFound)
            })
            try await app.testing().test(.POST, "/auth/login", afterResponse: { res in
                #expect(res.status == .notFound)
            })
            try await app.testing().test(.POST, "/auth/password/reset/email", afterResponse: { res in
                #expect(res.status == .notFound)
            })
        }
    }

    @Test
    func `Disabling only phone restoration keeps email reset routes`() async throws {
        try await withApp(configure: { app in
            try await configure(app, restoration: .init(phone: nil))
        }) { app in
            #expect(routeTable(app) == Self.baselineRoutes.subtracting(Self.phoneResetRoutes))
        }
    }

    @Test
    func `Disabling only email restoration keeps phone reset routes`() async throws {
        try await withApp(configure: { app in
            try await configure(app, restoration: .init(email: nil))
        }) { app in
            #expect(routeTable(app) == Self.baselineRoutes.subtracting(Self.emailResetRoutes))
        }
    }

    @Test
    func `Disabling only register keeps login routes`() async throws {
        try await withApp(configure: { app in
            try await configure(app, routes: .init(register: nil))
        }) { app in
            #expect(routeTable(app) == Self.baselineRoutes.subtracting(["GET auth/register", "POST auth/register"]))
        }
    }

    @Test
    func `Disabling only login keeps register routes`() async throws {
        try await withApp(configure: { app in
            try await configure(app, routes: .init(login: nil))
        }) { app in
            #expect(routeTable(app) == Self.baselineRoutes.subtracting(["GET auth/login", "POST auth/login"]))
        }
    }

    // MARK: - Service Guard

    private func expectRestorationUnavailable(
        restoration: Passage.Configuration.Restoration,
        user identifier: Identifier? = nil,
        _ action: @escaping @Sendable (Request) async throws -> Void
    ) async throws {
        try await withApp(configure: { app in
            try await configure(app, restoration: restoration)
        }) { app in
            if let identifier {
                let hash = try await app.password.async.hash("password123")
                _ = try await app.passage.storage.services.store.users.create(
                    identifier: identifier,
                    with: Credential.password(hash)
                )
            }

            app.get("test", "restoration") { req async throws -> String in
                do {
                    try await action(req)
                    return "completed"
                } catch AuthenticationError.restorationDeliveryNotAvailable {
                    return "unavailable"
                }
            }

            try await app.testing().test(.GET, "/test/restoration", afterResponse: { res in
                #expect(res.status == .ok)
                #expect(res.body.string == "unavailable")
            })
        }
    }

    @Test
    func `Requesting reset by email throws when email restoration is disabled`() async throws {
        try await expectRestorationUnavailable(
            restoration: .init(email: nil),
            user: .email("user@example.com")
        ) { req in
            try await req.restoration.requestReset(for: .email("user@example.com"))
        }
    }

    @Test
    func `Requesting reset by phone throws when phone restoration is disabled`() async throws {
        try await expectRestorationUnavailable(
            restoration: .init(phone: nil),
            user: .phone("+15555550100")
        ) { req in
            try await req.restoration.requestReset(for: .phone("+15555550100"))
        }
    }

    @Test
    func `Verifying reset by email throws when email restoration is disabled`() async throws {
        try await expectRestorationUnavailable(restoration: .init(email: nil)) { req in
            try await req.restoration.verifyReset(form: Passage.DefaultEmailPasswordResetVerifyForm(
                email: "user@example.com",
                code: "123456",
                newPassword: "newpassword123"
            ))
        }
    }

    @Test
    func `Verifying reset by phone throws when phone restoration is disabled`() async throws {
        try await expectRestorationUnavailable(restoration: .init(phone: nil)) { req in
            try await req.restoration.verifyReset(form: Passage.DefaultPhonePasswordResetVerifyForm(
                phone: "+15555550100",
                code: "123456",
                newPassword: "newpassword123"
            ))
        }
    }
}
