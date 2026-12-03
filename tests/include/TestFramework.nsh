!ifndef TEST_FRAMEWORK_NSH
!define TEST_FRAMEWORK_NSH

!include "LogicLib.nsh"
!include "FileFunc.nsh"

!pragma warning disable 6010

!define TEST_STACK_SENTINEL "__SIMPLE_PLUGIN_TEST_STACK_SENTINEL__"
!define TEST_DEFAULT_LOG_NAME "test-results.log"

Var TestLogHandle
Var TestCaseName
Var TestPassed
Var TestFailed
Var TestSkipped
Var TestDescription
Var TestActual
Var TestExpected
Var TestStackValue
Var TestDestructive

!macro TestBegin
  StrCpy $TestPassed 0
  StrCpy $TestFailed 0
  StrCpy $TestSkipped 0
  StrCpy $TestCaseName ""
  Call TestOpenLog
!macroend
!define TestBegin "!insertmacro TestBegin"

!macro TestEnd
  Call TestCloseLog
!macroend
!define TestEnd "!insertmacro TestEnd"

!macro TestCase Name
  StrCpy $TestCaseName "${Name}"
!macroend
!define TestCase "!insertmacro TestCase"

!macro TestSkip Description
  Push "${Description}"
  Call TestSkipCase
!macroend
!define TestSkip "!insertmacro TestSkip"

!macro StackMarker
  Push "${TEST_STACK_SENTINEL}"
!macroend
!define StackMarker "!insertmacro StackMarker"

!macro AssertStackBalanced
  Call TestAssertStackBalanced
!macroend
!define AssertStackBalanced "!insertmacro AssertStackBalanced"

!macro AssertEqual Actual Expected Description
  Push "${Expected}"
  Push "${Actual}"
  Push "${Description}"
  Call TestAssertEqual
!macroend
!define AssertEqual "!insertmacro AssertEqual"

!macro AssertEqualIgnoreCase Actual Expected Description
  Push "${Expected}"
  Push "${Actual}"
  Push "${Description}"
  Call TestAssertEqualIgnoreCase
!macroend
!define AssertEqualIgnoreCase "!insertmacro AssertEqualIgnoreCase"

!macro AssertNotEqual Actual Unexpected Description
  Push "${Unexpected}"
  Push "${Actual}"
  Push "${Description}"
  Call TestAssertNotEqual
!macroend
!define AssertNotEqual "!insertmacro AssertNotEqual"

!macro AssertLess Actual Limit Description
  Push "${Limit}"
  Push "${Actual}"
  Push "${Description}"
  Call TestAssertLess
!macroend
!define AssertLess "!insertmacro AssertLess"

!macro AssertBoolean Actual Description
  Push "0 or 1"
  Push "${Actual}"
  Push "${Description}"
  Call TestAssertBoolean
!macroend
!define AssertBoolean "!insertmacro AssertBoolean"

Function TestOpenLog
  Push $0
  Push $1

  ${GetParameters} $0

  ClearErrors
  ${GetOptions} $0 "/LOG=" $1
  ${If} ${Errors}
  ${OrIf} $1 == ""
    StrCpy $1 "$EXEDIR\${TEST_DEFAULT_LOG_NAME}"
  ${EndIf}

  FileOpen $TestLogHandle "$1" w

  ClearErrors
  ${GetOptions} $0 "/DESTRUCTIVE" $1
  ${If} ${Errors}
    StrCpy $TestDestructive 0
  ${Else}
    StrCpy $TestDestructive 1
  ${EndIf}

  Pop $1
  Pop $0
FunctionEnd

Function TestCloseLog
  FileWrite $TestLogHandle "SUMMARY passed=$TestPassed failed=$TestFailed skipped=$TestSkipped$\r$\n"
  FileClose $TestLogHandle

  ${If} $TestFailed > 0
    SetErrorLevel 1
  ${Else}
    SetErrorLevel 0
  ${EndIf}
FunctionEnd

Function TestPass
  IntOp $TestPassed $TestPassed + 1
  FileWrite $TestLogHandle "PASS  [$TestCaseName] $TestDescription$\r$\n"
FunctionEnd

Function TestFail
  IntOp $TestFailed $TestFailed + 1
  FileWrite $TestLogHandle "FAIL  [$TestCaseName] $TestDescription (expected: '$TestExpected', actual: '$TestActual')$\r$\n"
FunctionEnd

Function TestSkipCase
  Pop $TestDescription
  IntOp $TestSkipped $TestSkipped + 1
  FileWrite $TestLogHandle "SKIP  [$TestCaseName] $TestDescription$\r$\n"
FunctionEnd

Function TestAssertEqual
  Pop $TestDescription
  Pop $TestActual
  Pop $TestExpected

  ${If} $TestActual S== $TestExpected
    Call TestPass
  ${Else}
    Call TestFail
  ${EndIf}
FunctionEnd

Function TestAssertEqualIgnoreCase
  Pop $TestDescription
  Pop $TestActual
  Pop $TestExpected

  ${If} $TestActual == $TestExpected
    Call TestPass
  ${Else}
    Call TestFail
  ${EndIf}
FunctionEnd

Function TestAssertNotEqual
  Pop $TestDescription
  Pop $TestActual
  Pop $TestExpected

  ${If} $TestActual S!= $TestExpected
    Call TestPass
  ${Else}
    StrCpy $TestExpected "anything but '$TestExpected'"
    Call TestFail
  ${EndIf}
FunctionEnd

Function TestAssertLess
  Pop $TestDescription
  Pop $TestActual
  Pop $TestExpected

  ${If} $TestActual < $TestExpected
    Call TestPass
  ${Else}
    StrCpy $TestExpected "less than $TestExpected"
    Call TestFail
  ${EndIf}
FunctionEnd

Function TestAssertBoolean
  Pop $TestDescription
  Pop $TestActual
  Pop $TestExpected

  ${If} $TestActual S== "0"
  ${OrIf} $TestActual S== "1"
    Call TestPass
  ${Else}
    Call TestFail
  ${EndIf}
FunctionEnd

Function TestAssertStackBalanced
  StrCpy $TestDescription "NSIS stack is balanced after the plugin call"
  StrCpy $TestExpected "${TEST_STACK_SENTINEL}"

  ClearErrors
  Pop $TestActual

  ${If} ${Errors}
    StrCpy $TestActual "<empty stack>"
    Call TestFail
  ${ElseIf} $TestActual S== "${TEST_STACK_SENTINEL}"
    Call TestPass
  ${Else}
    Call TestFail

    ${Do}
      ClearErrors
      Pop $TestStackValue

      ${If} ${Errors}
      ${OrIf} $TestStackValue S== "${TEST_STACK_SENTINEL}"
        ${ExitDo}
      ${EndIf}
    ${Loop}
  ${EndIf}
FunctionEnd

!endif
