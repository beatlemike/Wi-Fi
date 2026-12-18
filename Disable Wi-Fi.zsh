#!/bin/zsh --no-rcs

####################################################################################################
#
# Disable Wi-Fi
#
####################################################################################################
#
# Description
#
#   Turns off Wi-Fi power and disables the Wi-Fi network service so Control Center shows
#   Wi-Fi as "Not Configured".
#
####################################################################################################
#
# HISTORY
#
#   Version 1.0.0, 12.17.2026, Mike Fredette (@beatlemike)
#
####################################################################################################

####################################################################################################
#
# Global Variables
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Variable Types
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

wifi_service="Wi-Fi"          # Network service name to disable
wifi_device=""                # Wi-Fi hardware device (ex: en0), filled in by getWiFiDevice

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# User
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Get the logged in user and their home folder
logged_in_user=$(/usr/bin/stat -f %Su /dev/console)
user_home=$(/usr/bin/dscl . -read "/Users/$logged_in_user" NFSHomeDirectory | /usr/bin/awk '{print $2}')

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Use the user's Logs folder if someone's logged in, otherwise the system Logs folder
if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
	log_dir="/Library/Logs/ORG"
else
	log_dir="$user_home/Library/Logs/ORG"
fi
log_name="Disable Wi-Fi $(/bin/date "+%Y-%m-%d %H.%M.%S").log"
logfile="$log_dir/$log_name"

####################################################################################################
#
# Functions
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Logs a timestamped message to terminal
logMe() {
	local msg="$1"
	local notimestamp="$2"

	if [[ -z "$msg" || -n "$notimestamp" ]]; then
		echo "$msg"
		[[ -n "$logfile" ]] && echo "$msg" >> "$logfile"
		return
	fi

	local ts
	ts=$(date "+%b %e %T")

	echo "$ts $msg"
	[[ -n "$logfile" ]] && echo "$ts $msg" >> "$logfile"
}

# Logs a success message
logSuccess() {
	logMe "✅ $1"
}

# Logs a warning message
logWarn() {
	logMe "⚠️ $1"
}

# Logs an error message
logError() {
	logMe "❌ $1"
}

# Logs the closing banner and exits with the given code
exitScript() {
	logMe ""
	logMe "================================================================" "banner"
	if [[ "$1" -eq 0 ]]; then
		logMe " ✅ Disable Wi-Fi Complete" "banner"
	else
		logMe " ❌ Disable Wi-Fi Failed ($1)" "banner"
	fi
	logMe "================================================================" "banner"

	exit "$1"
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Wi-Fi Hardware
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Finds the Wi-Fi device name on the line after "Wi-Fi" in the hardware port list
getWiFiDevice() {
	wifi_device=$(/usr/sbin/networksetup -listallhardwareports | /usr/bin/awk '/Wi-Fi/{getline; print $2}')
}

# Turns off Wi-Fi power on the detected device
disableWiFiPower() {
	if /usr/sbin/networksetup -setairportpower "$wifi_device" off >/dev/null 2>&1; then
		logSuccess "Wi-Fi power turned off on $wifi_device"
	else
		logError "Couldn't turn off Wi-Fi power on $wifi_device"
		exitScript 1
	fi
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Wi-Fi Network Service
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Disables the Wi-Fi network service (disabled services are listed with a leading *)
disableWiFiService() {
	local services
	services=$(/usr/sbin/networksetup -listallnetworkservices)

	# Already disabled, nothing to do
	if echo "$services" | /usr/bin/grep -qx "\*$wifi_service"; then
		logSuccess "Network service \"$wifi_service\" is already disabled"
		return
	fi

	# Service isn't there at all
	if ! echo "$services" | /usr/bin/grep -qx "$wifi_service"; then
		logWarn "Network service \"$wifi_service\" not present, skipping"
		return
	fi

	# Flip it off
	if /usr/sbin/networksetup -setnetworkserviceenabled "$wifi_service" off >/dev/null 2>&1; then
		logSuccess "Network service \"$wifi_service\" disabled"
	else
		logError "Couldn't disable network service \"$wifi_service\""
		exitScript 1
	fi
}

####################################################################################################
#
# Do The Thing
#
####################################################################################################

/bin/mkdir -p "$log_dir"
[[ "$log_dir" == "$user_home"* ]] && /usr/sbin/chown -R "$logged_in_user" "$log_dir"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Begin Log
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "================================================================" "banner"
logMe " Disable Wi-Fi" "banner"
logMe "================================================================" "banner"
logMe ""

logSuccess "Logged in user: $logged_in_user"
logSuccess "User home: $user_home"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Turn Off Wi-Fi Power
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Turn Off Wi-Fi Power" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# Find the Wi-Fi device, bail quietly if there isn't one
getWiFiDevice
if [[ -z "$wifi_device" ]]; then
	logWarn "No Wi-Fi device found"
	exitScript 0
fi
logSuccess "Wi-Fi device: $wifi_device"

# Power it down
disableWiFiPower
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Disable Wi-Fi Network Service
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Disable Wi-Fi Network Service" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

disableWiFiService

####################################################################################################
#
# Exit
#
####################################################################################################

exitScript 0