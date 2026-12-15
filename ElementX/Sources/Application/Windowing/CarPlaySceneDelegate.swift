//
// Copyright 2026 Element Creations Ltd.
//
// SPDX-License-Identifier: AGPL-3.0-only OR LicenseRef-Element-Commercial.
// Please see LICENSE files in the repository root for full details.
//

import CarPlay
import Combine
import Intents

/// Shows the active account's rooms on CarPlay. Selecting one in Chats hands the conversation over to Siri, in Calls starts a voice call.
final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    /// Set by the `AppCoordinator`, the same way the `SceneDelegate` is given its window manager.
    weak static var userSessionManager: UserSessionManagerProtocol?
    /// Set by the `Application`, so CarPlay can start the app when the phone's window never appears.
    weak static var appCoordinator: AppCoordinatorProtocol?
    
    private let chatsTemplate = CPListTemplate(title: L10n.commonChats, sections: [])
    private let callsTemplate = CPListTemplate(title: UntranslatedL10n.commonCalls, sections: [])
    private var roomListCancellable: AnyCancellable?
    
    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didConnect interfaceController: CPInterfaceController) {
        MXLog.info("CarPlay connected")
        // Launched by CarPlay alone, the main window's task never starts the app (and restores the sessions).
        Self.appCoordinator?.start()
        chatsTemplate.tabImage = UIImage(systemName: "message.fill")
        callsTemplate.tabImage = UIImage(systemName: "phone.fill")
        interfaceController.setRootTemplate(CPTabBarTemplate(templates: [chatsTemplate, callsTemplate]), animated: false, completion: nil)
        // Siri needs permission to send the replies dictated after picking a room.
        INPreferences.requestSiriAuthorization { status in MXLog.info("Siri authorization status: \(status.rawValue)") }
        
        // The sessions are ordered most recently active first, so the first one is on screen.
        roomListCancellable = Self.userSessionManager?.sessionsPublisher
            .map { sessions in
                sessions.first?.clientProxy.staticRoomSummaryProvider.roomListPublisher.eraseToAnyPublisher() ?? Just([]).eraseToAnyPublisher()
            }
            .switchToLatest()
            .throttle(for: .seconds(1), scheduler: DispatchQueue.main, latest: true)
            .sink { [weak self] rooms in
                self?.updateRooms(rooms)
            }
    }
    
    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didDisconnectInterfaceController interfaceController: CPInterfaceController) {
        MXLog.info("CarPlay disconnected")
        roomListCancellable = nil
    }
    
    // MARK: - Private
    
    private func updateRooms(_ rooms: [RoomSummary]) {
        let rooms = rooms
            .filter { $0.isJoined && !$0.isSpace }
            .prefix(CPListTemplate.maximumItemCount)
        
        let chatItems = rooms.map { room in
            CPMessageListItem(conversationIdentifier: room.id,
                              text: room.name,
                              leadingConfiguration: .init(leadingItem: .none, leadingImage: nil, unread: room.hasUnreadMessages),
                              trailingConfiguration: nil,
                              detailText: nil,
                              trailingText: nil)
        }
        
        let callItems = rooms.map { room in
            let item = CPListItem(text: room.name, detailText: nil)
            item.handler = { _, completion in
                // Goes through CallKit, which puts the call on CarPlay's own call screen.
                Self.appCoordinator?.handleAppRoute(.call(roomID: room.id, isVoiceCall: true, answeredFromCallKit: false), windowType: nil)
                completion()
            }
            return item
        }
        
        chatsTemplate.updateSections([CPListSection(items: Array(chatItems))])
        callsTemplate.updateSections([CPListSection(items: Array(callItems))])
    }
}
