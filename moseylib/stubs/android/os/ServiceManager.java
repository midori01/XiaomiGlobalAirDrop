package android.os;

public final class ServiceManager {
    public static native IBinder waitForDeclaredService(String name);
}
