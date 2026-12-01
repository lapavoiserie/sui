package sui.macros;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
#end

/**
	How a library hosts its own role on sui.

	`mui.macros.ExtensionRoles` lets a library add a role (`@:surface(MenuBar)`);
	this is the sui half: the library says which SwiftUI **scene** renders each
	declaration of it, and which Swift files that scene needs. Both from the
	library's `extraParams.hxml`, beside the role's registration:

	```
	--macro mui.macros.ExtensionRoles.register("MenuBar", ["sui"], "pavois-extras")
	--macro sui.macros.ExtensionScenes.register("MenuBar", "MenuBarExtraScene(surfaceId: \"{{id}}\", title: \"{{title}}\")", ["pavois/extras/sui/MenuBarExtraScene.swift"])
	```

	## The scene

	A Swift expression of type `some Scene`, emitted inside the generated
	`App.body`, once per declaration of the role, with `{{id}}` replaced by the
	surface's id and `{{title}}` by the application's name. The library's Swift
	usually wraps `DynamicSurfaceView(surfaceId:)`, which renders the
	declaration live like any other root — the role's tree is mounted as an
	extra root for every role a library hosts on sui, so the scene has
	something to show.

	A scene that exists on one Apple platform only is the library's to guard
	(`#if os(macOS)`), inside its own Swift; the expression is emitted as is.

	## The sources

	Paths the compiler can resolve on the class path, as a library's `.hx` are:
	put the Swift under the library's `src/` and name it from there. They are
	copied beside the generated Swift and compiled into the app.
**/
class ExtensionScenes {
	#if macro
	static var scenes:Map<String, {scene:String, sources:Array<String>}> = new Map();

	public static function register(role:String, scene:String, ?sources:Array<String>):Void {
		if (scenes.exists(role) && scenes.get(role).scene != scene) {
			Context.error('sui: two libraries give a scene for the extension role "$role".', Context.currentPos());
			return;
		}
		scenes.set(role, {scene: scene, sources: sources == null ? [] : sources});
	}

	public static function roles():Array<String> {
		var out = [for (k in scenes.keys()) k];
		out.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
		return out;
	}

	public static function sceneFor(role:String, id:String, title:String):String {
		return StringTools.replace(StringTools.replace(scenes.get(role).scene, "{{id}}", id), "{{title}}", title);
	}

	/** Copy every registered library's Swift beside the generated Swift. **/
	public static function copySources(outputDir:String):Void {
		for (role in roles())
			for (source in scenes.get(role).sources) {
				var path = try Context.resolvePath(source) catch (_:Dynamic) null;
				if (path == null) {
					Context.error('sui: the Swift "$source" given for the extension role "$role" is not on the class path.',
						Context.currentPos());
					continue;
				}
				sys.io.File.copy(path, outputDir + "/" + haxe.io.Path.withoutDirectory(source));
			}
	}
	#end

	/**
		The extension roles hosted on sui in this build, as an array literal:
		what `sui.mui.App` mounts as extra roots. Every role a library
		registered for sui, whether or not it gave a scene (a role without a
		scene is the library's bug, and the root costs one effect).
	**/
	public static macro function hostedRoles():Expr {
		// sui builds without mui too, and then has no extension roles at all.
		#if mui
		var names = mui.macros.ExtensionRoles.hostedOn("sui");
		#else
		var names:Array<String> = [];
		#end
		return macro $v{names};
	}
}
