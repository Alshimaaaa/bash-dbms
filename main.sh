DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DIR" || exit 1

run_basic(){
    if [[ -f ./dbms.sh ]]
    then
        bash ./dbms.sh
    else
        echo "dbms.sh not found"
    fi
}

run_gui(){
    if [[ ! -f ./dbms_gui.sh ]]
    then
        echo "dbms_gui.sh not found"
    elif ! command -v zenity > /dev/null 2>&1
    then
        echo "zenity is not installed (Fedora: sudo dnf install zenity)"
    elif [[ -z "$DISPLAY" && -z "$WAYLAND_DISPLAY" ]]
    then
        echo "No graphical display found. Run this from a desktop session."
    else
        bash ./dbms_gui.sh 2> /dev/null
    fi
}

run_sql(){
    if [[ -f ./dbms_sql.sh ]]
    then
        bash ./dbms_sql.sh
    else
        echo "dbms_sql.sh not found"
    fi
}


PS3="Select a number: "

while true
do
    COLUMNS=1
    picked=0

    echo ""
    echo "=========== bash-dbms ==========="

    select opt in "Basic Menu" "GUI" "SQL Mode" "Exit"
    do
        picked=1

        case "$opt" in

            "Basic Menu")
                run_basic
                ;;

            "GUI")
                run_gui
                ;;

            "SQL Mode")
                run_sql
                ;;

            "Exit")
                echo "Bye"
                exit 0
                ;;

            *)
                echo "Invalid option"
                ;;
        esac

        break
    done

    # Ctrl+D (end of input): leave instead of looping forever
    if [[ $picked -eq 0 ]]
    then
        echo ""
        exit 0
    fi
done
