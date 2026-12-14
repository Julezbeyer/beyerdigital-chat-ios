//
// Copyright 2026 Element Creations Ltd.
//
// SPDX-License-Identifier: AGPL-3.0-only OR LicenseRef-Element-Commercial.
// Please see LICENSE files in the repository root for full details.
//

import Intents

/// Sends messages dictated to Siri into the room identified by the intent's conversation, e.g. one picked on CarPlay.
final class SendMessageIntentHandler: NSObject, INSendMessageIntentHandling {
    private let userSessionManager: UserSessionManagerProtocol
    private let appLockService: AppLockServiceProtocol
    
    init(userSessionManager: UserSessionManagerProtocol, appLockService: AppLockServiceProtocol) {
        self.userSessionManager = userSessionManager
        self.appLockService = appLockService
    }
    
    nonisolated func resolveRecipients(for intent: INSendMessageIntent) async -> [INSendMessageRecipientResolutionResult] {
        // The room comes from the conversation identifier, so there are no recipients to resolve.
        intent.conversationIdentifier == nil ? [.unsupported()] : [.notRequired()]
    }
    
    nonisolated func resolveContent(for intent: INSendMessageIntent) async -> INStringResolutionResult {
        guard let content = intent.content, !content.isEmpty else { return .needsValue() }
        return .success(with: content)
    }
    
    nonisolated func resolveSpeakableGroupName(for intent: INSendMessageIntent) async -> INSpeakableStringResolutionResult {
        guard let roomID = intent.conversationIdentifier, let roomName = await roomName(for: roomID) else { return .notRequired() }
        return .success(with: INSpeakableString(spokenPhrase: roomName))
    }
    
    nonisolated func handle(intent: INSendMessageIntent) async -> INSendMessageIntentResponse {
        guard let roomID = intent.conversationIdentifier, let message = intent.content else {
            return INSendMessageIntentResponse(code: .failure, userActivity: nil)
        }
        
        let isSent = await send(message, to: roomID)
        return INSendMessageIntentResponse(code: isSent ? .success : .failure, userActivity: nil)
    }
    
    // MARK: - Private
    
    private func roomName(for roomID: String) -> String? {
        userSessionManager.activeSession?.clientProxy.roomSummaryForIdentifier(roomID)?.name
    }
    
    private func send(_ message: String, to roomID: String) async -> Bool {
        // Siri works while the device is locked, which would bypass the app lock.
        guard !appLockService.isEnabled else {
            MXLog.info("Refusing to send a message from Siri while the app lock is enabled.")
            return false
        }
        
        guard let userSession = userSessionManager.activeSession,
              case let .joined(roomProxy) = await userSession.clientProxy.roomForIdentifier(roomID) else {
            MXLog.error("Tried to send a message from Siri to an unavailable room: \(roomID)")
            return false
        }
        
        switch await roomProxy.timeline.sendMessage(message, html: nil, inReplyToEventID: nil, intentionalMentions: .empty) {
        case .success:
            return true
        case .failure(let error):
            MXLog.error("Failed sending a message from Siri: \(error)")
            return false
        }
    }
}
