/*
Serene programming language
Copyright (C) 2019-2025 Sameer Rahmani <lxsameer@lxsameer.com>

This program is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

This program is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with this program.  If not, see <https://www.gnu.org/licenses/>.
*/
package main

import (
	"fmt"
	"unicode/utf8"
)

var Version string

//export compile
func Compile(f string) string {
	src := &Source{Buffer: []byte(f), Len: utf8.RuneCountInString(f)}
	srcmgr := &SourceManager{
		Sources: map[string]*Source{
			"serene.core": src,
		},
	}
	return "hello" + string(srcmgr.Sources["serene.core"].Buffer)
}

func main() {
	fmt.Println(Compile(" sameer " + Version))
}
