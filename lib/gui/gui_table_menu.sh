#!/bin/bash
gui_table_menu(){
    while true
    do
    	choice=$(zenity --list --title="DB: $(basename "$CURRENT_DB")" --text="Menu" --column="Option" "Create Table" "List Tables" "Drop Table" "Insert into Table" "Select From Table" "Delete From Table" "Update Table" "Back to Main Menu" --width=350 --height=350)
	fail=$?
	if [[ $fail -ne 0 ]]
	then return
	fi
        case "$choice" in
            "Create Table")
                gui_create_table
                ;;

            "List Tables")
                gui_list_tables
                ;;

            "Drop Table")
                gui_drop_table
                ;;

            "Insert into Table")
                gui_insert_into_table
                ;;
            "Select From Table")
                gui_select_from_table
                ;;
            "Delete From Table")
                gui_delete_from_table
                ;; 
            "Update Table")
                gui_update_table
                ;;                              
            "Back to Main Menu")
                return
                ;;

            *)
                zenity --warning --text="Please select an option" ;;
        esac
    done
}



