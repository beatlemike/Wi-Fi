#!/bin/zsh --no-rcs

####################################################################################################
#
# Remove Wi-Fi from Control Center
#
####################################################################################################
#
# Description
#
#   Removes Wi-Fi controls from the logged-in user's Control Center grid.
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

bentobox_plist=""             # Control Center layout plist, filled in by findBentoBoxPlist
boxes_json=""                 # Decoded "boxes" JSON from the plist
wifi_ids="[]"                 # JSON array of Wi-Fi module IDs
work_dir=$(/usr/bin/mktemp -d) # Scratch folder for decoded plists

# Clean up the scratch folder no matter how we exit
trap '/bin/rm -rf "$work_dir"' EXIT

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
log_name="Remove Wi-Fi from Control Center $(/bin/date "+%Y-%m-%d %H.%M.%S").log"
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
		logMe " ✅ Remove Wi-Fi from Control Center Complete" "banner"
	else
		logMe " ❌ Remove Wi-Fi from Control Center Failed ($1)" "banner"
	fi
	logMe "================================================================" "banner"

	exit "$1"
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Control Center Layout
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Finds the user's bentoboxes plist in ByHost (the (N) keeps zsh quiet if nothing matches)
findBentoBoxPlist() {
	local matches
	matches=( "$user_home"/Library/Preferences/ByHost/com.apple.controlcenter.bentoboxes.*.plist(N) )
	bentobox_plist="${matches[1]}"
}

# Decodes the plist layers and collects the ID of every Wi-Fi module
getWiFiModuleIDs() {
	# "boxes" is stored as data, so plutil hands it back as base64
	boxes_json=$(/usr/bin/plutil -extract boxes raw -o - "$bentobox_plist" 2>/dev/null | /usr/bin/base64 -D)
	[[ -z "$boxes_json" ]] && return 1

	# displayablesData is a base64 plist tucked inside the JSON
	printf '%s' "$boxes_json" | /usr/bin/jq -r '.[0].displayablesData' | /usr/bin/base64 -D > "$work_dir/displayables.plist"

	# And modules is yet another plist inside that one (it's plists all the way down)
	/usr/bin/plutil -extract modules raw -o - "$work_dir/displayables.plist" 2>/dev/null | /usr/bin/base64 -D > "$work_dir/modules.plist"

	# Grab the ID of every module named WiFi
	wifi_ids=$(/usr/bin/plutil -convert json -o - "$work_dir/modules.plist" 2>/dev/null | /usr/bin/jq -c '[.[] | select(.moduleId == "WiFi") | .id.rawValue]')
	[[ -z "$wifi_ids" ]] && return 1

	return 0
}

# Drops the Wi-Fi modules from the grid and writes the plist back
removeWiFiFromGrid() {
	local new_json old_count new_count

	# Filter Wi-Fi IDs out of the grid
	new_json=$(printf '%s' "$boxes_json" | /usr/bin/jq -c --argjson ids "$wifi_ids" '.[0].grid.elements |= map(select(.id.rawValue | IN($ids[]) | not))')
	[[ -z "$new_json" ]] && return 1

	# Count before and after to see if anything actually left
	old_count=$(printf '%s' "$boxes_json" | /usr/bin/jq '.[0].grid.elements | length')
	new_count=$(printf '%s' "$new_json" | /usr/bin/jq '.[0].grid.elements | length')
	removed_count=$(( old_count - new_count ))
	[[ "$removed_count" -eq 0 ]] && return 0

	# Write the new boxes back as data and hand the file back to the user
	/usr/bin/plutil -replace boxes -data "$(printf '%s' "$new_json" | /usr/bin/base64)" "$bentobox_plist" || return 1
	/usr/sbin/chown "$logged_in_user" "$bentobox_plist"

	return 0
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
logMe " Remove Wi-Fi from Control Center" "banner"
logMe "================================================================" "banner"
logMe ""

# Nobody home, nothing to do
if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
	logWarn "No user logged in, skipping"
	exitScript 0
fi

logSuccess "Logged in user: $logged_in_user"
logSuccess "User home: $user_home"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Find Wi-Fi in Control Center
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Find Wi-Fi in Control Center" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# Locate the layout plist
findBentoBoxPlist
if [[ -z "$bentobox_plist" ]]; then
	logError "No Control Center bentoboxes plist found"
	exitScript 1
fi
logSuccess "Found plist: $bentobox_plist"

# Pull out the Wi-Fi module IDs
if ! getWiFiModuleIDs; then
	logError "Couldn't decode the Control Center layout"
	exitScript 1
fi

# No Wi-Fi module means we're already done
if [[ "$wifi_ids" == "[]" ]]; then
	logSuccess "No Wi-Fi module in Control Center"
	exitScript 0
fi
logSuccess "Wi-Fi module IDs: $wifi_ids"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Remove Wi-Fi from Control Center
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Remove Wi-Fi from Control Center" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# Pull Wi-Fi off the grid
if ! removeWiFiFromGrid; then
	logError "Couldn't write the updated Control Center layout"
	exitScript 1
fi

# Already gone from the grid
if [[ "$removed_count" -eq 0 ]]; then
	logSuccess "Wi-Fi isn't on the Control Center grid"
	exitScript 0
fi
logSuccess "Removed $removed_count Wi-Fi item(s) from the grid"

# Restart Control Center so it picks up the change
/usr/bin/killall ControlCenter 2>/dev/null
logSuccess "Restarted Control Center"

####################################################################################################
#
# Exit
#
####################################################################################################

exitScript 0