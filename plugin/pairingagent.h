#pragma once

#include <QObject>
#include <QString>
#include <QtQml/qqmlregistration.h>

// The shell's BlueZ pairing agent (org.bluez.Agent1, KeyboardDisplay) for QML.
//
// One agent per process, at /org/myelin/agent on the system bus connection Quickshell.Bluetooth uses: BlueZ
// routes a Pair() to the agent of the caller's bus name, so only pairings the shell starts reach it. Each
// PairingAgent is a handle; the agent is registered (and asked to be default) while any handle is active,
// so a hot reload (new handles before old ones go) keeps it and an open request.
//
// One request at a time, by `kind`:
// - "confirm": does the device show `passkey`? accept() or reject()
// - "passkey": the 6-digit passkey shown on the device; submit("123456")
// - "pin": a legacy PIN code (1-16 characters); submit("0000")
// - "displayPasskey": type `passkey` on the device; `entered` keys typed so far
// - "displayPin": type `pin` on the device
// - "authorize": the device pairs from its side (no code); accept() or reject()
// - "service": the device wants the service `uuid`; accept() or reject()
// "" is none. BlueZ never cancels display requests: dismiss() once paired; reject() cancels the pairing.
class PairingAgent: public QObject {
	Q_OBJECT
	QML_ELEMENT

	// True registers the agent with BlueZ (again after bluetoothd restarts)
	Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
	Q_PROPERTY(bool registered READ registered NOTIFY registeredChanged)
	// Became the default when it registered; stays true when a later agent takes that over (BlueZ won't say)
	Q_PROPERTY(bool isDefault READ isDefault NOTIFY registeredChanged)

	Q_PROPERTY(QString kind READ kind NOTIFY requestChanged)
	Q_PROPERTY(QString devicePath READ devicePath NOTIFY requestChanged)
	Q_PROPERTY(quint32 passkey READ passkey NOTIFY requestChanged)
	Q_PROPERTY(quint32 entered READ entered NOTIFY requestChanged)
	Q_PROPERTY(QString pin READ pin NOTIFY requestChanged)
	Q_PROPERTY(QString uuid READ uuid NOTIFY requestChanged)

public:
	explicit PairingAgent(QObject* parent = nullptr);
	~PairingAgent() override;

	[[nodiscard]] bool active() const;
	void setActive(bool active);
	[[nodiscard]] bool registered() const;
	[[nodiscard]] bool isDefault() const;
	[[nodiscard]] QString kind() const;
	[[nodiscard]] QString devicePath() const;
	[[nodiscard]] quint32 passkey() const;
	[[nodiscard]] quint32 entered() const;
	[[nodiscard]] QString pin() const;
	[[nodiscard]] QString uuid() const;

	// confirm, authorize, service: yes
	Q_INVOKABLE void accept();
	// Answers no, or cancels the pairing of a display request
	Q_INVOKABLE void reject();
	// pin: 1-16 characters; passkey: up to 6 digits. Anything else is ignored.
	Q_INVOKABLE void submit(const QString& text);
	// Drops the request; one that waits for an answer gets Canceled
	Q_INVOKABLE void dismiss();

signals:
	void activeChanged();
	void registeredChanged();
	void requestChanged();
	// A request ended: ok is false when it was rejected, canceled or dropped
	void finished(const QString& devicePath, bool ok);

private:
	bool mActive = false;
};
