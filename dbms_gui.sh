#!/bin/bash
DIR="$(cd "$(dirname "$0")" && pwd)"

source "$DIR/lib/common.sh"
source "$DIR/lib/gui/gui_db.sh"
source "$DIR/lib/gui/gui_common.sh"
source "$DIR/lib/gui/gui_table_menu.sh"
source "$DIR/lib/gui/tables/gui_ddl.sh"
source "$DIR/lib/gui/tables/gui_insert.sh"
source "$DIR/lib/gui/tables/gui_update.sh"
source "$DIR/lib/gui/tables/gui_select.sh"
source "$DIR/lib/gui/tables/gui_delete.sh"

while true
do
	choice=$(zenity --list --title="DBMS" --text="Menu" --column="Option" "Create DB" "List DBs" "Connect to DB" "Drop DB" "Exit" --width=350 --height=350)
	fail=$?
	if [[ $fail -ne 0 ]]
	then exit 0
	fi
	case "$choice" in
	"Create DB") gui_create_db ;;
	"List DBs") gui_list_dbs ;;
	"Connect to DB") gui_connect_db ;;  
	"Drop DB") gui_drop_db ;; 
	"Exit") exit 0 ;;
	*) zenity --warning --text="Please select an option" ;;
	esac
done













