
#!/usr/bin/env bash

# ============================================================
# SYSTEM HEALTH REPORT SCRIPT
# ============================================================
# This script collects basic Linux server health information:
# CPU usage, RAM usage, disk usage, top 5 memory-consuming
# processes, and open listening ports.
#
# The generated report is saved as a dated text file.
# ============================================================


# ------------------------------------------------------------
# 1. SHEBANG
# ------------------------------------------------------------
# #! tells the operating system which interpreter to use.
# /usr/bin/env searches for the requested interpreter in PATH.
# bash means this script must be executed using Bash.
#
# Using env makes the script more portable across systems
# where Bash might be installed in different locations.


# ------------------------------------------------------------
# 2. STRICT MODE
# ------------------------------------------------------------
# set modifies Bash execution behavior.
#
# -e:
# Exit when a command fails, subject to Bash's conditional
# and other documented exceptions.
#
# -E:
# Make ERR traps inherited by functions, command substitutions,
# and subshell environments. Useful when an ERR trap is defined.
#
# -u:
# Treat references to unset variables as errors.
# This helps detect misspelled or undefined variable names.
#
# -o pipefail:
# Make a pipeline return a failure status if any command
# in the pipeline fails, rather than only checking the last one.
#
# Together, these options help detect errors early and
# prevent the script from silently producing incomplete results.

set -Eeuo pipefail


# ------------------------------------------------------------
# 3. CONFIGURATION VARIABLES
# ------------------------------------------------------------

# REPORT_DIR stores the directory where reports will be saved.
#
# ${VARIABLE:-DEFAULT} is Bash parameter expansion.
# It means:
# - Use VARIABLE if it is set and not empty.
# - Otherwise, use DEFAULT.
#
# $HOME is an environment variable containing the current
# user's home directory.
#
# This allows users to override the report directory without
# modifying the script:
# REPORT_DIR="/var/log/health" ./health-report.sh

REPORT_DIR="${REPORT_DIR:-"$HOME/health-reports"}"


# TIMESTAMP stores the current date and time.
#
# $(command) is called Command Substitution.
# It executes the command and replaces the expression
# with the command's output.
#
# date formats:
# %Y = Four-digit year
# %m = Month
# %d = Day
# %H = Hour (24-hour format)
# %M = Minutes
# %S = Seconds
#
# Example output:
# 2026-12-27_00-36-20
#
# Double quotes preserve the resulting value as one string.

TIMESTAMP="$(date '+%Y-%m-%d_%H-%M-%S')"


# REPORT_FILE stores the complete output file path.
#
# ${REPORT_DIR} expands to the report directory.
# ${TIMESTAMP} expands to the current timestamp.
#
# The final filename contains the date and time to identify
# when the report was generated.

REPORT_FILE="$REPORT_DIR/health-report-$TIMESTAMP.txt"


# ------------------------------------------------------------
# 4. CREATE REPORT DIRECTORY
# ------------------------------------------------------------

# mkdir means Make Directory.
#
# -p:
# Create parent directories if they do not exist.
# Do not return an error if the directory already exists.
#
# Quotes protect paths containing spaces from being split
# into multiple command arguments.

mkdir -p "$REPORT_DIR"


# ------------------------------------------------------------
# 5. START REPORT - COMMAND GROUPING AND REDIRECTION
# ------------------------------------------------------------

# { } groups multiple commands into one command group.
#
# This allows us to redirect the output of all commands
# inside the group to a single report file.
#
# IMPORTANT:
# There must be a space after { and before }.
# The group must end with a newline or semicolon before }.
#
# Redirection:
#
# > "$REPORT_FILE"
# Redirects Standard Output (stdout, file descriptor 1)
# to the report file.
# Creates the file if it does not exist.
# Overwrites the file if it already exists.
#
# 2>&1
# Redirects Standard Error (stderr, file descriptor 2)
# to the same destination as Standard Output.
#
# Linux standard streams:
# 0 = stdin  (input)
# 1 = stdout (normal output)
# 2 = stderr (error output)
#
# This ensures both normal output and error messages
# from the report commands are written into the file.

{
    # --------------------------------------------------------
    # 6. REPORT HEADER
    # --------------------------------------------------------

    # echo prints text to Standard Output.
    # Double quotes preserve spaces and allow variable expansion.
    # echo without arguments prints an empty line.

    echo "========================================"
    echo "        SYSTEM HEALTH REPORT"
    echo "========================================"


    # hostname displays the current machine's hostname.
    #
    # $(hostname) executes the command and inserts its output
    # into the echo statement.
    #
    # This helps identify which server generated the report.

    echo "Hostname: $(hostname)"


    # date displays the current system date and time.

    echo "Date: $(date)"
    echo


    # --------------------------------------------------------
    # 7. CPU USAGE
    # --------------------------------------------------------

    echo "========== CPU USAGE =========="

    # if executes commands based on a condition.
    # command -v checks whether a command is available in PATH.
    #
    # mpstat is a CPU monitoring utility provided by sysstat.
    #
    # > /dev/null discards normal output.
    # 2>&1 redirects error output to the same destination.
    #
    # The condition succeeds if mpstat is installed.

    if command -v mpstat >/dev/null 2>&1; then

        # mpstat 1 1:
        # First argument (1)  = interval between samples in seconds.
        # Second argument (1) = number of reports to display.
        #
        # Use mpstat when available to display CPU statistics.

        mpstat 1 1


    # elif means "else if".
    # If mpstat is unavailable, check whether /proc/stat
    # exists and is readable.
    #
    # [[ ]] is Bash's conditional expression syntax.
    # -r checks whether a file is readable.

    elif [[ -r /proc/stat ]]; then

        # ----------------------------------------------------
        # AWK: PROCESSING CPU STATISTICS
        # ----------------------------------------------------

        # awk is a text-processing language commonly used
        # in Linux for extracting fields and performing calculations.
        #
        # General syntax:
        # awk 'pattern { action }' filename
        #
        # /^cpu / is a regular expression:
        # ^ means the beginning of the line.
        # cpu followed by a space matches the aggregate CPU row.
        #
        # This avoids matching individual CPU cores such as cpu0.

        awk '/^cpu / {

            # $5 represents the fifth field in the current line.
            # In /proc/stat, this field represents idle CPU time.
            #
            # $1 = cpu
            # $2 = user
            # $3 = nice
            # $4 = system
            # $5 = idle

            idle = $5

            # Initialize the total CPU time counter.

            total = 0

            # ------------------------------------------------
            # FOR LOOP
            # ------------------------------------------------
            # General syntax:
            # for (initialization; condition; update) {
            #     commands
            # }
            #
            # i = 2:
            # Start from the second field, skipping the CPU name.
            #
            # i <= NF:
            # Continue until the last field.
            # NF means Number of Fields in the current line.
            #
            # i++:
            # Increment i by one in each iteration.
            #
            # total += $i:
            # Add the current field value to total.
            # This is shorthand for total = total + $i.

            for (i = 2; i <= NF; i++) total += $i


            # ------------------------------------------------
            # PRINTF AND CPU CALCULATIONS
            # ------------------------------------------------
            #
            # printf formats output.
            #
            # %.2f = Display a floating-point number
            #        with two decimal places.
            #
            # %%   = Print a literal percentage symbol.
            # \n   = New line.
            #
            # Idle percentage:
            # (idle / total) * 100
            #
            # Approximate used percentage:
            # 100 - idle percentage.
            #
            # NOTE:
            # This single snapshot calculates an approximate
            # average since boot, not instantaneous CPU usage.

            printf "CPU idle: %.2f%%\n", idle * 100 / total

            printf "CPU used (approx): %.2f%%\n",
                100 - (idle * 100 / total)

        }' /proc/stat


    # else executes when neither mpstat nor readable /proc/stat
    # is available.

    else

        echo "CPU information unavailable"

    # fi closes the if / elif / else conditional block.

    fi

    echo


    # --------------------------------------------------------
    # 8. RAM USAGE
    # --------------------------------------------------------

    echo "========== RAM USAGE =========="

    # free displays memory and swap usage.
    #
    # -h means Human Readable.
    # It converts large byte values into KB, MB, or GB.
    #
    # Useful columns:
    # total     = Total memory
    # used      = Used memory
    # free      = Completely unused memory
    # shared    = Shared memory
    # buff/cache = Buffers and cache
    # available = Estimated memory available to applications

    free -h

    echo


    # --------------------------------------------------------
    # 9. DISK USAGE
    # --------------------------------------------------------

    echo "========== DISK USAGE =========="

    # df means Disk Free.
    # It displays filesystem storage usage.
    #
    # -h means Human Readable.
    #
    # Useful columns:
    # Filesystem = Filesystem or storage device
    # Size       = Total filesystem size
    # Used       = Used space
    # Avail      = Available space
    # Use%       = Percentage of used space
    # Mounted on = Mount point
    #
    # Unlike du, which measures file and directory sizes,
    # df reports filesystem-level usage.

    df -h

    echo


    # --------------------------------------------------------
    # 10. TOP 5 PROCESSES BY MEMORY USAGE
    # --------------------------------------------------------

    echo "========== TOP 5 PROCESSES =========="

    # ps displays information about running processes.
    #
    # -e = Select all processes.
    # -o = Specify the output columns.
    #
    # pid  = Process ID.
    # comm = Command name.
    # %mem = Percentage of physical memory used.
    # %cpu = CPU usage percentage.
    #
    # --sort=-%mem:
    # Sort processes by memory usage in descending order.
    # The minus sign means highest values appear first.
    #
    # | is a Pipe:
    # It sends the output of ps as input to head.
    #
    # head -n 6:
    # Display the first six lines.
    #
    # Why six lines?
    # One line is the column header.
    # The remaining five lines represent the top five processes.

    ps -eo pid,comm,%mem,%cpu --sort=-%mem | head -n 6

    echo


    # --------------------------------------------------------
    # 11. OPEN LISTENING PORTS
    # --------------------------------------------------------

    echo "========== OPEN LISTENING PORTS =========="

    # Check whether the ss command is installed.
    #
    # ss is a modern Linux utility for inspecting sockets
    # and network connections.

    if command -v ss >/dev/null 2>&1; then

        # ss options:
        # -t = TCP sockets
        # -u = UDP sockets
        # -l = Listening sockets
        # -n = Display numeric addresses and port numbers
        #     instead of resolving service names.
        #
        # This displays listening TCP and UDP sockets.

        ss -tuln


    # elif checks for netstat if ss is unavailable.
    #
    # netstat is an older network monitoring utility.

    elif command -v netstat >/dev/null 2>&1; then

        # netstat options:
        # -t = TCP
        # -u = UDP
        # -l = Listening sockets
        # -n = Numeric addresses and ports

        netstat -tuln


    # If neither utility exists, print an informative message.

    else

        echo "Neither ss nor netstat is installed"

    # Close the conditional block.

    fi

    echo


    # --------------------------------------------------------
    # 12. REPORT FOOTER
    # --------------------------------------------------------

    # Print the final report separator and success message.

    echo "========================================"
    echo "Report generated successfully"
    echo "========================================"


# ------------------------------------------------------------
# 13. FINAL OUTPUT REDIRECTION
# ------------------------------------------------------------

# } closes the command group.
#
# > "$REPORT_FILE":
# Saves all Standard Output from the grouped commands
# into the report file.
#
# 2>&1:
# Sends Standard Error to the same report file.
#
# The complete report is therefore stored in one dated file.

} > "$REPORT_FILE" 2>&1


# ------------------------------------------------------------
# 14. CONFIRMATION MESSAGE
# ------------------------------------------------------------

# This echo is OUTSIDE the command group.
#
# Therefore, it is printed to the terminal instead of
# being written into the report file.
#
# "$REPORT_FILE" expands to the full report path.

echo "Health report saved to: $REPORT_FILE"
