#!/bin/bash
set -e

LOGFILE="/var/log/apt-maintenance.log"
WALLPAPER_URL="https://docs.google.com/uc?export=download&id=1ZsxDxh8c7eKIRSb3efS9WVvxOHGsq2lA"
WALLPAPER_PATH="/usr/share/backgrounds/Xpressbees.jpg"

{
    echo "=============================="
    echo "APT Maintenance Run: $(date)"
    echo "=============================="

    # -----------------------------
    # APT Maintenance
    # -----------------------------
    echo "Running APT maintenance..."
    sudo apt-mark manual hplip hplip-data printer-driver-hpcups
    sudo apt-get update
    sudo apt-get dist-upgrade -y
    sudo apt-get clean
    sudo apt-get autoclean
    sudo apt-get autoremove -y

 # -----------------------------
    # Download Wallpaper
    # -----------------------------
    echo "Downloading wallpaper..."
    wget -q --no-check-certificate "$WALLPAPER_URL" -O "$WALLPAPER_PATH"

    # Validate file (must not be empty and must be image)
    if [ ! -s "$WALLPAPER_PATH" ]; then
        echo "Wallpaper download failed or empty file!"
        exit 1
    fi

    FILE_TYPE=$(file --mime-type -b "$WALLPAPER_PATH")
    if [[ "$FILE_TYPE" != image/* ]]; then
        echo "Downloaded file is NOT an image (likely HTML from Google Drive)"
        exit 1
    fi

    # Fix permissions
    chown root:root "$WALLPAPER_PATH"
    chmod 644 "$WALLPAPER_PATH"

    echo "Wallpaper downloaded and verified."

    # -----------------------------
    # Apply Wallpaper
    # -----------------------------
    echo "Applying wallpaper..."

    USERS=$(who | grep '(:' | awk '{print $1}' | sort -u)

    if [ -z "$USERS" ]; then
        echo "No logged-in users found. Skipping wallpaper change."
    else
        for user in $USERS; do
            USER_ID=$(id -u "$user")

            DISPLAY=:0
            DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$USER_ID/bus"

            # Detect desktop safely
            DESKTOP=$(sudo -u "$user" DISPLAY=$DISPLAY DBUS_SESSION_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS printenv XDG_CURRENT_DESKTOP 2>/dev/null || echo "UNKNOWN")

            echo "--------------------------------"
            echo "User: $user"
            echo "Desktop: $DESKTOP"

            # -----------------------------
            # GNOME (Ubuntu)
            # -----------------------------
            if [[ "$DESKTOP" == *"GNOME"* ]] || [[ "$DESKTOP" == "UNKNOWN" ]]; then
                echo "Applying GNOME wallpaper..."

                sudo -u "$user" DISPLAY=$DISPLAY DBUS_SESSION_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS bash -c "
                gsettings set org.gnome.desktop.background picture-uri ''
                sleep 1
                gsettings set org.gnome.desktop.background picture-uri 'file://$WALLPAPER_PATH'
                gsettings set org.gnome.desktop.background picture-uri-dark 'file://$WALLPAPER_PATH'
                gsettings set org.gnome.desktop.background picture-options 'stretched'
                "

            # -----------------------------
            # Cinnamon (Linux Mint)
            # -----------------------------
            elif [[ "$DESKTOP" == *"Cinnamon"* ]] || [[ "$DESKTOP" == *"X-Cinnamon"* ]]; then
                echo "Applying Cinnamon wallpaper..."

                sudo -u "$user" DISPLAY=$DISPLAY DBUS_SESSION_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS bash -c "
                gsettings set org.cinnamon.desktop.background picture-uri ''
                sleep 1
                gsettings set org.cinnamon.desktop.background picture-uri 'file://$WALLPAPER_PATH'
                gsettings set org.cinnamon.desktop.background picture-options 'stretched'
                "

            # -----------------------------
            # KDE Plasma
            # -----------------------------
            elif [[ "$DESKTOP" == *"KDE"* ]]; then
                echo "Applying KDE wallpaper..."

                sudo -u "$user" DISPLAY=$DISPLAY DBUS_SESSION_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS bash -c "
                qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript \"
                var allDesktops = desktops();
                for (i=0;i<allDesktops.length;i++) {
                    d = allDesktops[i];
                    d.wallpaperPlugin = 'org.kde.image';
                    d.currentConfigGroup = Array('Wallpaper','org.kde.image','General');
                    d.writeConfig('Image', 'file://$WALLPAPER_PATH');
                }
                \"
                " || echo "KDE wallpaper command failed"
            else
                echo "Unsupported desktop: $DESKTOP"
            fi

            echo "Wallpaper applied for $user"
        done
    fi

    
    echo "----- Completed Successfully -----"
    echo

} 2>&1 | tee -a "$LOGFILE"
