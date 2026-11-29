import Vapor

extension Passage.Views {

    struct RouteCollection: Vapor.RouteCollection, Sendable {

        let group: [PathComponent]
        let config: Passage.Configuration.Views
        let routes: Passage.Configuration.Routes
        let restoration: Passage.Configuration.Restoration
        let passwordless: Passage.Configuration.Passwordless
        let federatedLogin: Passage.Configuration.FederatedLogin
        let passkey: Passage.Configuration.Passkey?

        func boot(routes builder: any RoutesBuilder) throws {
            let grouped = group.isEmpty ? builder : builder.grouped(group)

            if let _ = config.register, let register = routes.register {
                grouped.get(register.path) { req in
                    try await req.views.renderRegisterView()
                }
            }

            if let _ = config.login, let login = routes.login {
                grouped.get(login.path) { req in
                    try await req.views.renderLoginView()
                }
            }

            if let _ = config.passwordResetRequest {
                if let email = restoration.email {
                    grouped.get(email.routes.request.path) { req in
                        try await req.views.renderResetPasswordRequestView(
                            for: .email
                        )
                    }
                }
                if let phone = restoration.phone {
                    grouped.get(phone.routes.request.path) { req in
                        try await req.views.renderResetPasswordRequestView(
                            for: .phone
                        )
                    }
                }
            }

            if let _ = config.passwordResetConfirm {
                if let email = restoration.email {
                    grouped.get(email.routes.verify.path) { req in
                        try await req.views.renderResetPasswordConfirmView(
                            for: .email
                        )
                    }
                }
                if let phone = restoration.phone {
                    grouped.get(phone.routes.verify.path) { req in
                        try await req.views.renderResetPasswordConfirmView(
                            for: .phone
                        )
                    }
                }
            }

            if let _ = config.magicLinkRequest, let emailMagicLink = passwordless.emailMagicLink {
                grouped.get(emailMagicLink.routes.request.path) { req in
                    try await req.views.renderMagicLinkRequestView()
                }
            }

            // MARK: Account Linking Views

            // Select account to link
            if let _ = config.linkAccountSelect {
                grouped.get(federatedLogin.linkAccountSelectPath) { req in
                    try await req.views.renderLinkAccountSelectView()
                }
            }

            // Verify account to link
            if let _ = config.linkAccountVerify {
                grouped.get(federatedLogin.linkAccountVerifyPath) { req in
                    try await req.views.renderLinkAccountVerifyView()
                }
            }

            if let routes = passkey?.routes {
                grouped.group(routes.group) { group in
                    if config.passkeyGuestRegistration != nil, let route = routes.guestRegistrationBegin {
                        group.get(route.path) { req in
                            try await req.views.renderPasskeyGuestRegistrationView()
                        }
                    }
                    if config.passkeyAuthentication != nil {
                        group.get(routes.authenticationBegin.path) { req in
                            try await req.views.renderPasskeyAuthenticationView()
                        }
                    }
                }
            }
        }

    }

}
