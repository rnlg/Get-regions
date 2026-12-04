#!/usr/bin/env wolframscript
(* ::Package:: *)

(*
makeNormaliz.wls - written by Roman Lee.
Builds the ConvexHullNormaliz LibraryLink extension (a thin wrapper over
the C++ API of libnormaliz) using the Makefile in this directory, runs a
self-test, and installs the library where FindLibrary["ConvexHullNormaliz"]
can find it.

The script first checks whether the libgmp that ships with Wolfram is
compatible with libflint (a dependency of libnormaliz).  libflint built
against classic GMP requires the internal symbol __gmpn_add_nc.
  * If Wolfram's libgmp already exports it, the preload helper GmpBootstrap
    is NOT needed: only ConvexHullNormaliz.so is built and installed.
  * Otherwise GmpBootstrap.so is built too, and it must be loaded before
    ConvexHullNormaliz (the script and GetRegions.wl handle that).
*)
(* work in the directory containing this script, wherever it is launched from *)
scriptDir = If[Head[$InputFileName] === File, First[$InputFileName], ToString[$InputFileName]];
scriptDir = DirectoryName[scriptDir];
If[!StringStartsQ[scriptDir, "/"], scriptDir = AbsoluteName[scriptDir]];
SetDirectory[scriptDir];

red = "\033[1;31m"; green = "\033[1;32m"; reset = "\033[0m";

fail = Function[msg, (WriteLine["stdout", red <> msg <> reset]; Quit[])];

(* Run `make <args>` in this directory regardless of where the script is launched from. *)
runMake[args_String] := RunProcess[{"sh", "-c", "make " <> args}, ProcessDirectory -> scriptDir];

(* Locate the directory holding WolframLibrary.h (Linux/macOS conventions). *)
wolframInclude = FileNameJoin[{$InstallationDirectory, "SystemFiles","IncludeFiles","C"}];
If[!FileExistsQ[FileNameJoin[{wolframInclude, "WolframLibrary.h"}]],
  fail["WolframLibrary.h not found. Install Wolfram or build manually with: make WOLFRAM_INCLUDE=<dir>"]];

(* Is Wolfram's own libgmp compatible with libflint / libnormaliz?           *)
gmpClassicSymbol = "__gmpn_add_nc";

wlgmp = Module[{files},
  files = FileNames["libgmp.*", FileNameJoin[{$InstallationDirectory, "SystemFiles", "Libraries"}], Infinity];
  If[files =!= {}, First[files], $Failed]
  ];

needBootstrap = Not[(wlgmp =!= $Failed) && Module[{out},
  out = Quiet@RunProcess[{"nm", "-D", wlgmp}, "StandardOutput"];
  (out =!= $Failed) &&MemberQ[StringSplit[out], gmpClassicSymbol]
  ]];

If[needBootstrap,
  WriteLine["stdout", "Wolfram libgmp is " <> red <> "NOT" <> reset <> " compatible with libnormaliz; building GmpBootstrap as a workaround."],
  WriteLine["stdout", "Wolfram libgmp is compatible with libnormaliz."]];

(* Extra flag passed to `make`: build only the wrapper when bootstrap is unneeded. *)
skipFlag = If[needBootstrap, "", " SKIP_BOOTSTRAP=1"];

WriteLine["stdout", "Building ConvexHullNormaliz library..."];
comp = runMake["CXX=g++ CC=gcc WOLFRAM_INCLUDE=" <> wolframInclude <> skipFlag];
If[comp["ExitCode"] =!= 0, fail["Compilation error:\n" <> comp["StandardOutput"] <> comp["StandardError"]]];
lib = scriptDir <> "ConvexHullNormaliz.so";
If[!FileExistsQ[lib], fail["Expected file ConvexHullNormaliz.so was not created."]];
boot = If[needBootstrap, scriptDir <> "GmpBootstrap.so", $Failed];
If[needBootstrap && !FileExistsQ[boot], fail["Expected file GmpBootstrap.so was not created."]];

WriteLine["stdout", "Testing the library..."];
(* GmpBootstrap must be loaded first: it preloads the system GMP into the
   global symbol scope, which libnormaliz/libflint need inside the kernel. *)
If[needBootstrap, Quiet@LibraryLoad[boot]];
fn = Quiet@LibraryFunctionLoad[lib, "NormalizInnerNormals", {{Integer, 2, "Constant"}}, {Integer, 2}];
If[MatchQ[fn, _LibraryFunction] =!= True, fail["Library load error."]];
got = Sort@fn@{{0, 0}, {1, 0}, {0, 1}};
WriteLine["stdout", "    NormalizInnerNormals[{{0,0},{1,0},{0,1}}] => " <> ToString[got]];
If[got =!= Sort[{{-1, -1}, {0, 1}, {1, 0}}], fail["Self-test failed: unexpected normals: " <> ToString[got]]];

WriteLine["stdout", "Installing to " <> $UserBaseDirectory <> "/SystemFiles/LibraryResources/" <> $SystemID <> "/"];
inst = runMake["install INSTALL_DIR=" <> FileNameJoin[{$UserBaseDirectory, "SystemFiles/LibraryResources", $SystemID}] <> skipFlag];
If[inst["ExitCode"] =!= 0, fail["Installation error:\n" <> inst["StandardOutput"] <> inst["StandardError"]]];

WriteLine["stdout", green <> "Done." <> reset <>
  If[needBootstrap,
    "\n GmpBootstrap.so and ConvexHullNormaliz.so installed." <>
    "\n InnerNormals will automatically use Method->\"normaliz\".",
    "\n ConvexHullNormaliz.so installed (no GmpBootstrap needed)." <>
    "\n InnerNormals will automatically use Method->\"normaliz\"."]];
Quit[]
