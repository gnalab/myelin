#pragma once

#include <QDBusUnixFileDescriptor>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// The shell's own logind session (org.freedesktop.login1) for the lock screen: logind's lock and unlock
// requests, the coming sleep, the session's LockedHint, and a sleep delay lock.
//
// The session is logind's "auto" for this process, else $XDG_SESSION_ID; its real object path is resolved
// first, since a match on .../session/auto never fires. Native because Quickshell has no logind API: the
// signals need a system bus match, the delay inhibitor (an fd) must be held before PrepareForSleep, and
// `busctl monitor` needs root. Each object talks to logind on its own: a hot reload takes a new delay
// before the old object goes away with its own.
class Logind: public QObject {
	Q_OBJECT
	QML_ELEMENT

	// The session was found and its LockedHint read
	Q_PROPERTY(bool available READ available NOTIFY availableChanged)
	// The session's object path, "" until found
	Q_PROPERTY(QString sessionPath READ sessionPath NOTIFY availableChanged)
	// Set by the locker (or compositor) while locked; it outlives a crashed locker
	Q_PROPERTY(bool lockedHint READ lockedHint NOTIFY lockedHintChanged)
	// logind waits for its release, at most InhibitDelayMaxSec, before the system sleeps
	Q_PROPERTY(bool sleepDelayHeld READ sleepDelayHeld NOTIFY sleepDelayHeldChanged)

public:
	explicit Logind(QObject* parent = nullptr);

	[[nodiscard]] bool available() const;
	[[nodiscard]] QString sessionPath() const;
	[[nodiscard]] bool lockedHint() const;
	[[nodiscard]] bool sleepDelayHeld() const;

	// Allowed for the session's own user
	Q_INVOKABLE void setLockedHint(bool locked);
	// Takes a sleep delay lock unless one is held or on its way
	Q_INVOKABLE void takeSleepDelay();
	// Closes every copy of the delay fd, so the sleep goes ahead; a lock still on its way closes on arrival
	Q_INVOKABLE void releaseSleepDelay();

signals:
	void availableChanged();
	void lockedHintChanged();
	void sleepDelayHeldChanged();
	// loginctl lock-session / unlock-session
	void lockRequested();
	void unlockRequested();
	// start true: about to sleep; false: woke up
	void prepareForSleep(bool start);

private slots:
	void handleLock();
	void handleUnlock();
	void handleSleep(bool start);
	void handlePropertiesChanged(const QString& interface, const QVariantMap& changed, const QStringList& invalidated);

private:
	void resolve(const QString& name, bool fallback);
	void subscribe();
	void readLockedHint();
	void setHint(bool locked);
	void warnOnce(const QString& key, const QString& message);

	QString mPath;
	bool mAvailable = false;
	bool mLockedHint = false;
	// A dup QtDBus keeps open until the last copy goes; invalid while none is held
	QDBusUnixFileDescriptor mDelay;
	// An Inhibit call is out
	bool mDelayPending = false;
	// Cleared by releaseSleepDelay, so a reply arriving after it is dropped
	bool mDelayWanted = false;
	QStringList mWarned;
};
