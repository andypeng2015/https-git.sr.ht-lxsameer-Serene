{- Serene programming language
Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>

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
-}
module Serene.Graph

import Data.IORef
import Data.List
import Data.SortedMap

import Serene.Reader
import Serene.Core
import Serene.HighLevel.Expression
import Serene.TT.Term
import Serene.Value


-------------------------------------------------------------------------------
-- Node & Namespace
-------------------------------------------------------------------------------
mutual
  public export
  data NodeState
    = AST        Syntax
    | Semantic   Expr
    | Elaborated Term
    | Checked    Term Value
    -- ^ Type checked term + its type as Value
    | Evaluated  Value Value
    -- ^ Evaluated Value plus its type as Value
    | BlackHole

  ||| A single node in the graph: its mutable state plus its Metadata.
  public export
  record Node where
    constructor MkNode
    state : IORef NodeState

  public export
  record Namespace where
    constructor MkNS
    name : Name
    nodes : IORef (SortedMap Name Node)

-- The XML stlyle show output is just for debugging
public export
Show Namespace where
  show ns = ns.name

-- Make it total here
public export covering
Show NodeState where
  show (AST stx)         = "<ast>\{show stx}</ast>"
  show (Semantic e)      = "<semantic>\{show e}</semantic>"
  show (Elaborated t)    = "<elaborated>\{show t}</elaborated>"
  show (Checked t v)     = "<checked><term>\{show t}</term><type>\{show v}</type></checked>"
  show (Evaluated v t)   = "<evaluated><val>\{show v}</val><type>\{show t}</type></evaluated>"
  show BlackHole         = "<blackhole/>"

-------------------------------------------------------------------------------
-- Graph
-------------------------------------------------------------------------------

||| The central mutable graph of named entities.
||| Outer IORef allows adding/removing nodes.
||| Each node has its own IORef for in-place state transitions.
public export
record Graph where
  constructor MkGraph
  nodes          : IORef (SortedMap Name Namespace)

||| Create a new empty graph.
public export
newGraph : IO Graph
newGraph = do
  nodes <- newIORef empty
  pure (MkGraph nodes)


||| Add a Namespace to the graph.
public export
addNamespace : Graph -> Namespace -> ResultIO ()
addNamespace g ns = do
  liftIO $ modifyIORef g.nodes (insert ns.name ns)
  ok ()

||| Add a node to the graph.
public export
addNode : Namespace -> Name -> NodeState -> ResultIO ()
addNode ns name st = do
  ref <- liftIO $ newIORef st
  liftIO $ modifyIORef ns.nodes (insert name $ MkNode ref)
  ok ()


||| Look up a namespace by name.
public export
lookupNamespace : Graph -> Name -> ResultIO Namespace
lookupNamespace g name = do
  m <- liftIO $ readIORef g.nodes
  case lookup name m of
    -- TODO: provide a metadata for the lookup site instead of absurdMetadata here
    Nothing   => failure absurdMetadata CantResolveSymbol "Unknown name: \{name}"
    Just ns   => ok ns


||| Look up a node by name.
public export
lookupNode : Namespace -> Name -> ResultIO Node
lookupNode ns name = do
  m <- liftIO $ readIORef ns.nodes
  case lookup name m of
    -- TODO: provide a metadata for the lookup site instead of absurdMetadata here
    Nothing   => failure absurdMetadata CantResolveSymbol "Unknown name: \{name}"
    Just node => ok node

-------------------------------------------------------------------------------
-- GraphIO
-------------------------------------------------------------------------------
public export
record GraphIO a where
  constructor MkGraphIO
  runGraphIO : Namespace -> ResultIO a

export
Functor GraphIO where
  map f a = MkGraphIO $ \ns => do
    res <- runGraphIO a ns
    ok $ f res

export
Applicative GraphIO where
  pure a = MkGraphIO $ \ns => ok a
  gf <*> ga = MkGraphIO $ \ns => do
    f <- runGraphIO gf ns
    x <- runGraphIO ga ns
    ok $ f x

export
Monad GraphIO where
  ga >>= f = MkGraphIO $ \ns => do
    a <- runGraphIO ga ns
    runGraphIO (f a) ns
