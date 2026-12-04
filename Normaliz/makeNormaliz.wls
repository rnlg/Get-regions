#!/usr/bin/env wolframscript
(* ::Package:: *)

(*
makeNormaliz.wls - written by Roman Lee.
Builds the ConvexHullNormaliz LibraryLink extension (a thin wrapper over
the C++ API of libnormaliz) using the Makefile in this
directory, runs a self-test, and installs the library where
FindLibrary["ConvexHullNormaliz"] can find it.
*)
(* work in the directory containing this script, wherever it is launched from *)
scriptDir = If[Head[$InputFileName] === File, First[$InputFileName], ToString[$InputFileName]];
scriptDir = DirectoryName[scriptDir];
If[!StringStartsQ[scriptDir, "/"], scriptDir = AbsoluteName[scriptDir]];
SetDirectory[scriptDir];;

red = "\033[1;31m"; green = "\033[1;32m"; reset = "\033[0m";

fail = Function[msg, (WriteLine["stdout", red <> msg <> reset]; Quit[])];

(* Run `make <args>` in this directory regardless of where the script is launched from. *)
runMake[args_String] := RunProcess[{"sh", "-c", "make " <> args}, ProcessDirectory -> scriptDir];

(* Locate the directory holding WolframLibrary.h (Linux/macOS conventions). *)
includeCandidates = {
  FileNameJoin[{$InstallationDirectory, "SystemFiles/IncludeFiles/C"}],
  "/usr/local/Wolfram/Wolfram/15.0/SystemFiles/IncludeFiles/C",
  "/Applications/Mathematica.app/Contents/MacOS"};
foundIncludes = Select[includeCandidates, FileExistsQ[FileNameJoin[{#, "WolframLibrary.h"}]] &];
If[foundIncludes === {},
  fail["WolframLibrary.h not found. Install Wolfram or build manually with: make WOLFRAM_INCLUDE=<dir>"]];
wolframInclude = First[foundIncludes];

WriteLine["stdout", "Building ConvexHullNormaliz library..."];
comp = runMake["CXX=g++ CC=gcc WOLFRAM_INCLUDE=" <> wolframInclude];
If[comp["ExitCode"] =!= 0, fail["Compilation error:\n" <> comp["StandardOutput"] <> comp["StandardError"]]];
lib = scriptDir <> "ConvexHullNormaliz.so";
boot = scriptDir <> "GmpBootstrap.so";
If[!FileExistsQ[lib] || !FileExistsQ[boot], fail["Expected files ConvexHullNormaliz.so and GmpBootstrap.so were not created."]];

WriteLine["stdout", "Testing the library..."];
(* GmpBootstrap must be loaded first: it preloads the system GMP into the
   global symbol scope, which libnormaliz/libflint need inside the kernel. *)
Quiet@LibraryLoad[boot];
fn = Quiet@LibraryFunctionLoad[lib, "NormalizInnerNormals", {{Integer, 2, "Constant"}}, {Integer, 2}];
If[MatchQ[fn, _LibraryFunction] =!= True, fail["Library load error."]];
got = Sort@fn@{{0, 0}, {1, 0}, {0, 1}};
WriteLine["stdout", "    NormalizInnerNormals[{{0,0},{1,0},{0,1}}] => " <> ToString[got]];
If[got =!= Sort[{{-1, -1}, {0, 1}, {1, 0}}], fail["Self-test failed: unexpected normals: " <> ToString[got]]];

WriteLine["stdout", "Installing to " <> $UserBaseDirectory <> "/SystemFiles/LibraryResources/" <> $SystemID <> "/"];
inst = runMake["install INSTALL_DIR=" <> FileNameJoin[{$UserBaseDirectory, "SystemFiles/LibraryResources", $SystemID}]];
If[inst["ExitCode"] =!= 0, fail["Installation error:\n" <> inst["StandardOutput"] <> inst["StandardError"]]];

WriteLine["stdout", green <> "Done." <> reset <>
  "\n Now InnerNormals will automatically use Method->\"normaliz\"."];
Quit[]
