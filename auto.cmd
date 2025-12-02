@echo off
SETLOCAL EnableDelayedExpansion

:: --- 0. INPUT REQUEST ---
echo.
echo =========================================================
echo ENTER THE FULL PATH TO THE SOLUTION OR PROJECT FILE
echo Examples: 
echo   C:\path\to\your\SolutionName.sln
echo   C:\path\to\your\ProjectName.csproj
echo =========================================================
SET /P PROJECT_PATH="Solution/Project Path (.sln or .csproj): "

IF NOT DEFINED PROJECT_PATH (
    echo.
    echo Error: Path not specified. Aborting.
    GOTO :END
)

:: Removes quotes if the user added them
SET PROJECT_PATH=%PROJECT_PATH:"=%

:: Verify the file exists
IF NOT EXIST "!PROJECT_PATH!" (
    echo.
    echo Error: File not found at: !PROJECT_PATH!
    GOTO :END
)

:: Verify it's a .sln or .csproj file
echo !PROJECT_PATH! | findstr /i /c:".sln" /c:".csproj" >nul
IF ERRORLEVEL 1 (
    echo.
    echo Error: File must be a .sln or .csproj file
    GOTO :END
)

:: --- CONFIGURATION ---
:: Create timestamp folder for this test run
FOR /F "tokens=1-6 delims=/:., " %%a IN ("%DATE% %TIME%") DO (
    SET timestamp=%%c%%b%%a-%%d%%e%%f
)
SET timestamp=!timestamp: =0!

:: Create main folder with timestamp
SET RUN_FOLDER=%CD%\TestRun_!timestamp!
SET RESULTS_DIR=!RUN_FOLDER!\TestResults
SET TARGET_REPORT_DIR=!RUN_FOLDER!\coverage-report

echo.
echo =========================================================
echo Test run folder: !RUN_FOLDER!
echo =========================================================

:: Create directories
IF NOT EXIST "!RUN_FOLDER!" mkdir "!RUN_FOLDER!"
IF NOT EXIST "!RESULTS_DIR!" mkdir "!RESULTS_DIR!"

echo.
echo --- 1. EXECUTE TEST AND COLLECT COVERAGE ---
echo Running dotnet test for: !PROJECT_PATH!
echo Output directory: !RESULTS_DIR!

:: Executes tests
dotnet test "!PROJECT_PATH!" --collect:"XPlat Code Coverage" --results-directory "!RESULTS_DIR!"

IF ERRORLEVEL 1 (
    echo.
    echo Error during dotnet test execution. Aborting.
    GOTO :END
)

echo.
echo --- 2. SEARCH FOR ALL COVERAGE FILES ---

:: Build a list of all coverage.cobertura.xml files using dir command
SET COVERAGE_FILES=
SET FILE_COUNT=0

FOR /F "delims=" %%F IN ('dir /S /B "!RESULTS_DIR!\coverage.cobertura.xml" 2^>nul') DO (
    IF !FILE_COUNT! EQU 0 (
        SET "COVERAGE_FILES=%%F"
    ) ELSE (
        SET "COVERAGE_FILES=!COVERAGE_FILES!;%%F"
    )
    SET /A FILE_COUNT+=1
    echo Found coverage file !FILE_COUNT!: %%F
)

IF !FILE_COUNT! EQU 0 (
    echo.
    echo Error: No coverage.cobertura.xml files found in !RESULTS_DIR!
    echo.
    echo Listing directory structure:
    echo.
    dir /S /B "!RESULTS_DIR!"
    echo.
    echo Make sure your test projects have the coverlet.collector package installed:
    echo    dotnet add package coverlet.collector
    GOTO :END
)

echo.
echo Total coverage files found: !FILE_COUNT!

:: --- 3. GENERATE COVERAGE REPORT ---
echo.
echo --- 3. GENERATE COVERAGE REPORT ---
echo ReportGenerator input files: !COVERAGE_FILES!
echo ReportGenerator output directory: !TARGET_REPORT_DIR!

:: Create target directory if it doesn't exist
IF NOT EXIST "!TARGET_REPORT_DIR!" mkdir "!TARGET_REPORT_DIR!"

:: Check if ReportGenerator is available
WHERE reportgenerator >nul 2>nul
IF ERRORLEVEL 1 (
    echo.
    echo Error: ReportGenerator tool not found!
    echo.
    echo Please install it using:
    echo    dotnet tool install -g dotnet-reportgenerator-globaltool
    echo.
    echo Then restart your command prompt and try again.
    GOTO :END
)

:: Execute ReportGenerator with all coverage files, excluding generated code
reportgenerator -reports:"!COVERAGE_FILES!" -targetdir:"!TARGET_REPORT_DIR!" -reporttypes:Html -classfilters:-System.Text.RegularExpressions.Generated.*;-MessagePack.Formatters.*;-*.g.cs

IF ERRORLEVEL 1 (
    echo.
    echo Error during ReportGenerator report generation.
    GOTO :END
)

:: Verify the index.html was created
IF NOT EXIST "!TARGET_REPORT_DIR!\index.html" (
    echo.
    echo Error: index.html was not generated in !TARGET_REPORT_DIR!
    echo.
    echo Contents of target directory:
    dir "!TARGET_REPORT_DIR!"
    GOTO :END
)

echo.
echo =========================================================
echo SUCCESS! OPERATION COMPLETE!
echo =========================================================
echo Test run folder: !RUN_FOLDER!
echo Coverage report: !TARGET_REPORT_DIR!\index.html
echo =========================================================
echo.
echo Opening report in default browser...
start "" "!TARGET_REPORT_DIR!\index.html"

:END
echo.
ENDLOCAL
pause