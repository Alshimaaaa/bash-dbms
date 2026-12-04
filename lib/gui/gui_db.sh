#!/bin/bash

gui_create_db(){
	local db_name
	db_name=$(zenity --entry --text="DB Name:" --width=350) || return
	if ! is_valid_name "$db_name"
	then
		zenity --error --text="Invalid name"
		return
	fi
	if [[ -d "$DB/$db_name" ]]
	then
		zenity --error --text="DB already exists"
		return
	fi
	mkdir "$DB/$db_name" 
	zenity --info --text="Database '$db_name' created successfully" 
}

gui_list_dbs(){
	local dbs
	dbs=$(ls -1 "$DB")
	if [[ -z "$dbs" ]]
	then
		zenity --info --text="No databases exist" --title="Databases"
		return
	fi
	ls -1 "$DB" | zenity --list --title="Databases" --text="Databases" --column="DB Name" --width=350 --height=350 > /dev/null
}

gui_connect_db(){
	local dbs
	dbs=$(ls -1 "$DB")
	if [[ -z "$dbs" ]]
	then
		zenity --info --text="No databases exist" --title="Databases"
		return
	fi
	local name=$(ls -1 "$DB" | zenity --list --title="Connect" --text="Choose a db" --column="DB Name" --width=350 --height=350) || return

	if [[ -z "$name" ]]
	then
		zenity --info --text="You must select a db"
		return
	fi
	CURRENT_DB="$DB/$name"
	gui_table_menu
	CURRENT_DB=""
   
}

gui_drop_db(){
	local dbs
	dbs=$(ls -1 "$DB")
	if [[ -z "$dbs" ]]
	then
		zenity --info --text="No databases exist" --title="Databases"
		return
	fi
	local name=$(ls -1 "$DB" | zenity --list --title="Drop" --text="Choose a db" --column="DB Name" --width=350 --height=350) || return

	if [[ -z "$name" ]]
	then
		zenity --info --text="You must select a db"
		return
	fi
	
	if zenity --question --title="Confirm" --text="Are you sure you want to drop $name?"
	then
		rm -r -- "$DB/$name"
		zenity --info --text="Database '$name' dropped"
	fi
}

