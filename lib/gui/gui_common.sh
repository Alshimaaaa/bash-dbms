#!/bin/bash
W=500
H=450
S=1.4

zenity(){
	GDK_DPI_SCALE=$S command zenity "$@" --width=$W --height=$H
}

gui_select_table(){
	CURRENT_TABLE=""
	if [[ -z "$(ls "$CURRENT_DB" | grep '\.meta$')" ]]
	then
		zenity --info --text="No tables exist"
		return 1
	fi
	
	tab_name=$(ls -1 "$CURRENT_DB" | grep '\.meta$' | cut -d. -f1 | zenity --list --title="Select table" --text="Tables" --column="Table Name" --width=350 --height=350) || return 1
	
	if [[ -z "$tab_name" ]]
	then
		zenity --error --text="You must select a table"
		return 1s
	else
		CURRENT_TABLE="$tab_name"
		return 0
	fi
	
}
