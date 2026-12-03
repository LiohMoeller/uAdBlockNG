import QtQuick 2.4
import QtQuick.Layouts 1.1
import Qt.labs.settings 1.0
import Lomiri.Components 1.3
import Lomiri.Components.Popups 1.3
import Lomiri.Components.ListItems 1.3 as ListItem
import UAdBlock 1.0
/*!
    \brief MainView with a Label and Button elements.
*/

MainView {
    // objectName for functional testing purposes (autopilot-qt5)
    objectName: "mainView"

    // Note! applicationName needs to match the "name" field of the click manifest
    applicationName: "uadblock.mariogrip"

    width: units.gu(100)
    height: units.gu(75)

    Settings {
        id: settings
        property string lastUpdate: "Never"
        property bool blockAds: true
        property bool blockFakeNews: false
        property bool blockGambling: false
        property bool blockAdult: false
        property bool blockSocial: false
    }

    property var source: 'https://raw.githubusercontent.com/LiohMoeller/uAdBlockNG/master/host-files/hosts'
    property var updateFile: "https://raw.githubusercontent.com/LiohMoeller/uAdBlockNG/master/host-files/updated"
    property var categorySource: 'https://raw.githubusercontent.com/LiohMoeller/uAdBlockNG/master/host-files/hosts-'
    property var target: '/etc/hosts'
    property var workDir: '/var/lib/misc/uAdBlockNG'
    property var blocklist: '/var/lib/misc/uAdBlockNG/hosts.blocklist'
    property var original: '/var/lib/misc/uAdBlockNG/hosts.without-adblock'

    property var cmdList: []

    property var uBlockEnabled: false
    property var noUpdate: false

    function checkForNewVersion(cb)
    {
        aIndicator.visible = true;
        var xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function() {
            if (xhr.readyState == XMLHttpRequest.DONE) {
                var newVersion = xhr.responseText;
                aIndicator.visible = false;
                cb(newVersion);
            }
        }
        xhr.open('GET', updateFile, true);
        xhr.send(null);
    }

    function nextCmd(){
        if (cmdList.length == 0)
            return done();
        var next= cmdList.shift()
        console.log("next", next)
        cmd.sudo(next)
    }

    function done(){
        uBlockEnabled = (cmd.shell("cmp " + target + " " + blocklist) == 0)
        if (uBlockEnabled) {
            settings.lastUpdate = Date.now()/1000
            lastUpdated.value = timeConverter(settings.lastUpdate)
        }
        aIndicator.visible = false;
    }

    function sudo(cmd){
        cmdList.push(cmd)
    }

    function optional_mount(){
        const hostsInWritablePath = (cmd.shell("mountpoint -q /etc/hosts") == 0);
        if (hostsInWritablePath)
            return;

        sudo("mount -o rw,remount /")
    }

    // Append a downloaded category list to the generated hosts file. The command
    // is passed directly to QProcess (not through a shell), so keep the Python
    // expression as a single, whitespace-free argument.
    function appendList(url, name){
        var listFile = workDir + "/hosts-" + name;
        sudo("wget -q " + url + " -O " + listFile);
        sudo("python3 -c open('" + blocklist + "','a').write(open('" + listFile + "').read())");
    }

    function block(){
        aIndicator.visible = true;
        error.visible = false;
        errorLog.visible = false;
        optional_mount()
        sudo("mkdir -p " + workDir);
        if (!cmd.fileExists(original))
            sudo("cp " + target + " " + original)

        // Start from the saved system hosts file on every rebuild. This keeps
        // existing local entries and prevents old selections from lingering.
        sudo("cp " + original + " " + blocklist)
        if (settings.blockAds)
            appendList(source, "ad");
        if (settings.blockFakeNews)
            appendList(categorySource + "fakenews", "fakenews");
        if (settings.blockGambling)
            appendList(categorySource + "gambling", "gambling");
        if (settings.blockAdult)
            appendList(categorySource + "porn", "porn");
        if (settings.blockSocial)
            appendList(categorySource + "social", "social");

        sudo("cp " + blocklist + " " + target)
        nextCmd()
    }

    function unblock(){
        aIndicator.visible = true;
        optional_mount()
        sudo("cp " + original + " " + target)
        nextCmd()
    }

    function timeConverter(UNIX_timestamp){
      function ii(i, len) {
          var s = i + "";
          len = len || 2;
          while (s.length < len) s = "0" + s;
          return s;
      }
      if (!(new Date(UNIX_timestamp * 1000)).getTime() > 0)
          return "Never"
      var a = new Date(UNIX_timestamp * 1000);
      var months = [i18n.tr('Jan'), i18n.tr('Feb'), i18n.tr('Mar'), i18n.tr('Apr'), i18n.tr('May'), i18n.tr('Jun'), i18n.tr('Jul'), i18n.tr('Aug'), i18n.tr('Sep'), i18n.tr('Oct'), i18n.tr('Nov'), i18n.tr('Dec')];
      var year = a.getFullYear();
      var month = months[a.getMonth()];
      var date = a.getDate();
      var hour = ii(a.getHours());
      var min = ii(a.getMinutes());
      var sec = ii(a.getSeconds());
      var time = date + ' ' + month + ' ' + year + ' ' + hour + ':' + min + ':' + sec ;
      return time;
    }

    Page {
        title: i18n.tr("uAdBlockNG")

        ActivityIndicator {
          id: aIndicator
          opacity: visible ? 1 : 0
          visible: false
          running: visible
          anchors {
              verticalCenter: parent.verticalCenter
              horizontalCenter: parent.horizontalCenter
          }
        }

        Flickable {
            anchors.fill: parent
            visible: !aIndicator.visible
            contentHeight: configuration.childrenRect.height
            clip: true

            Column {
                id: configuration
                anchors.fill: parent

                ListItem.SingleValue {
                    objectName: "WarningItem"
                    height: warningColumn.childrenRect.height + units.gu(2)

                    Column {
                        anchors.fill: parent
                        anchors.topMargin: units.gu(1)

                        id: warningColumn
                        spacing: units.gu(2)
                        Icon {
                            id: warnIcon
                            width: parent.width/4
                            height: width
                            name: "security-alert"
                            anchors.horizontalCenter: parent.horizontalCenter
                        }
                    }
                }

                ListItem.Standard {
                    text: i18n.tr("uAdBlockNG enabled")
                    enabled: true
                    control: Switch {
                        id: enableSw
                        checked: uBlockEnabled
                        onClicked: {
                            if(uBlockEnabled){
                                unblock()
                            } else {
                                block()
                            }
                        }
                    }
                    Component.onCompleted: {
                        uBlockEnabled = (cmd.shell("cmp " + target + " " + blocklist) == 0)
                    }
                }

                ListItem.Standard {
                    text: i18n.tr("Adware and Malware")
                    control: Switch {
                        checked: settings.blockAds
                        onClicked: {
                            settings.blockAds = checked;
                            if (uBlockEnabled) block();
                        }
                    }
                }
                ListItem.Standard {
                    text: i18n.tr("Fakenews sites")
                    control: Switch {
                        checked: settings.blockFakeNews
                        onClicked: {
                            settings.blockFakeNews = checked;
                            if (uBlockEnabled) block();
                        }
                    }
                }
                ListItem.Standard {
                    text: i18n.tr("Gambling sites")
                    control: Switch {
                        checked: settings.blockGambling
                        onClicked: {
                            settings.blockGambling = checked;
                            if (uBlockEnabled) block();
                        }
                    }
                }
                ListItem.Standard {
                    text: i18n.tr("Adult sites")
                    control: Switch {
                        checked: settings.blockAdult
                        onClicked: {
                            settings.blockAdult = checked;
                            if (uBlockEnabled) block();
                        }
                    }
                }
                ListItem.Standard {
                    text: i18n.tr("Social sites")
                    control: Switch {
                        checked: settings.blockSocial
                        onClicked: {
                            settings.blockSocial = checked;
                            if (uBlockEnabled) block();
                        }
                    }
                }

                ListItem.SingleValue {
                    id: lastUpdated
                    enabled: uBlockEnabled
                    objectName: "lastUpdate"
                    text: i18n.tr("Last updated")
                    value: {
                        return timeConverter(settings.lastUpdate)
                    }
                }

                ListItem.SingleValue {
                    text: i18n.tr("Check for update")
                    progression: !noUpdate
                    enabled: uBlockEnabled
                    onClicked: {
                        checkForNewVersion(function(newVersion) {
                            if (newVersion > settings.lastUpdate){
                                var popup = PopupUtils.open(newVersionPopup)
                                popup.accepted.connect(function() {
                                    block()
                                })
                                popup.rejected.connect(function() {
                                     console.log("nope")
                                })
                                value = i18n.tr("Updated")
                            }else
                                value = i18n.tr("No update available")
                            noUpdate = true
                        })
                    }
                }

                Label {
                    text: i18n.tr("Error")
                    color: "red"
                    visible: false
                    id: error
                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        top: parent.top
                    }
                }

                TextArea {
                    id: errorLog
                    visible: false
                    readOnly: true
                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        top: error.bottom
                    }
                }
            }
        }

        Cmd {
            id: cmd

            onFinished: {
                if (!success){
                    cmdList = []
                    nextCmd();
                    error.visible = true;
                    errorLog.visible = true;
                    errorLog.text = stdout
                    return;
                }

                if (!busy)
                    nextCmd()
            }

            onPasswordRequested: {
                var popup = PopupUtils.open(passwordPopup)
                popup.accepted.connect(function(password) {
                    cmd.providePassword(password);
                })
                popup.rejected.connect(function() {
                    cmdList = []
                    nextCmd();
                    cmd.cancel();
                })
            }
        }

        Component {
            id: newVersionPopup
            Dialog {
                id: newVersionDialog
                title: i18n.tr("New version available")
                text: i18n.tr("New blocklist available. Update now?")

                signal accepted()
                signal rejected()

                Button {
                    text: i18n.tr("Yes")
                    color: LomiriColors.green
                    onClicked: {
                        newVersionDialog.accepted()
                        PopupUtils.close(newVersionDialog)
                    }
                }
                Button {
                    text: i18n.tr("No")
                    color: LomiriColors.red
                    onClicked: {
                        newVersionDialog.rejected();
                        PopupUtils.close(newVersionDialog)
                    }
                }
            }
        }

        Component {
            id: passwordPopup
            Dialog {
                id: passwordDialog
                title: i18n.tr("Enter password")
                text: i18n.tr("Your password is required for this action:")

                signal accepted(string password)
                signal rejected()

                TextField {
                    id: passwordTextField
                    echoMode: TextInput.Password
                }
                Button {
                    text: i18n.tr("OK")
                    color: LomiriColors.green
                    onClicked: {
                        passwordDialog.accepted(passwordTextField.text)
                        PopupUtils.close(passwordDialog)
                    }
                }
                Button {
                    text: i18n.tr("Cancel")
                    color: LomiriColors.red
                    onClicked: {
                        passwordDialog.rejected();
                        PopupUtils.close(passwordDialog)
                    }
                }
            }
        }
    }
}
