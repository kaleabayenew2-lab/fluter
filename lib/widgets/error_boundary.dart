import 'package:flutter/material.dart';
import '../tailwind.dart';

class ErrorBoundary extends StatefulWidget {
  final Widget child;
  final Widget Function(Object error, StackTrace stackTrace)? errorBuilder;

  const ErrorBoundary({
    super.key,
    required this.child,
    this.errorBuilder,
  });

  @override
  State<ErrorBoundary> createState() => _ErrorBoundaryState();
}

class _ErrorBoundaryState extends State<ErrorBoundary> {
  Object? _error;
  StackTrace? _stackTrace;

  @override
  void initState() {
    super.initState();
  }

  void _resetError() {
    setState(() {
      _error = null;
      _stackTrace = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return widget.errorBuilder?.call(_error!, _stackTrace!) ??
          _DefaultErrorDisplay(
            error: _error!,
            stackTrace: _stackTrace!,
            onRetry: _resetError,
          );
    }
    return widget.child;
  }
}

class _DefaultErrorDisplay extends StatelessWidget {
  final Object error;
  final StackTrace stackTrace;
  final VoidCallback onRetry;

  const _DefaultErrorDisplay({
    required this.error,
    required this.stackTrace,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTailwind.backgroundLight,
      appBar: AppBar(
        title: Text('Error Occurred', style: AppTailwind.heading2),
        backgroundColor: AppTailwind.errorRed,
        foregroundColor: AppTailwind.white,
      ),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(AppTailwind.spacing4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.error_outline,
                color: AppTailwind.errorRed,
                size: 64,
              ),
              SizedBox(height: AppTailwind.spacing4),
              Text(
                'Something went wrong',
                style: AppTailwind.heading1,
              ),
              SizedBox(height: AppTailwind.spacing3),
              Text(
                'An unexpected error occurred while using the app. Please try again or contact support if the problem persists.',
                style: AppTailwind.bodyMedium,
              ),
              SizedBox(height: AppTailwind.spacing4),
              Container(
                padding: EdgeInsets.all(AppTailwind.spacing3),
                decoration: BoxDecoration(
                  color: AppTailwind.errorRed.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(AppTailwind.radiusLg),
                  border: Border.all(color: AppTailwind.errorRed.withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Error Details:',
                      style: AppTailwind.heading2.copyWith(
                        color: AppTailwind.errorRed,
                      ),
                    ),
                    SizedBox(height: AppTailwind.spacing2),
                    Text(
                      _getErrorMessage(error),
                      style: AppTailwind.bodySmall,
                    ),
                    if (_isApiError(error)) ...[
                      SizedBox(height: AppTailwind.spacing2),
                      Text(
                        'This appears to be a server or network error. Please check your internet connection and try again.',
                        style: AppTailwind.bodySmall.copyWith(
                          color: AppTailwind.errorRed,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(height: AppTailwind.spacing4),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try Again'),
                      style: AppTailwind.primaryButton,
                    ),
                  ),
                  SizedBox(width: AppTailwind.spacing3),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        // Show detailed error info
                        showDialog(
                          context: context,
                          builder: (_) => _ErrorDetailsDialog(
                            error: error,
                            stackTrace: stackTrace,
                          ),
                        );
                      },
                      icon: const Icon(Icons.info_outline),
                      label: const Text('Details'),
                      style: AppTailwind.secondaryButton,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getErrorMessage(Object error) {
    if (error is Exception) {
      final message = error.toString();
      
      // Handle common API errors
      if (message.contains('server error') || message.contains('500')) {
        return 'Server Error: The server encountered an unexpected error. Please try again later.';
      } else if (message.contains('connection') || message.contains('network')) {
        return 'Network Error: Unable to connect to the server. Please check your internet connection.';
      } else if (message.contains('timeout')) {
        return 'Timeout Error: The request took too long to complete. Please try again.';
      } else if (message.contains('404') || message.contains('not found')) {
        return 'Not Found: The requested resource was not found on the server.';
      } else if (message.contains('401') || message.contains('unauthorized')) {
        return 'Authentication Error: You need to log in to access this resource.';
      } else if (message.contains('403') || message.contains('forbidden')) {
        return 'Permission Error: You don\'t have permission to access this resource.';
      } else if (message.contains('Exception:')) {
        return message.replaceFirst('Exception: ', '');
      }
    }
    return error.toString();
  }

  bool _isApiError(Object error) {
    final message = error.toString().toLowerCase();
    return message.contains('server') ||
           message.contains('network') ||
           message.contains('connection') ||
           message.contains('timeout') ||
           message.contains('404') ||
           message.contains('500') ||
           message.contains('401') ||
           message.contains('403');
  }
}

class _ErrorDetailsDialog extends StatelessWidget {
  final Object error;
  final StackTrace stackTrace;

  const _ErrorDetailsDialog({
    required this.error,
    required this.stackTrace,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Error Details', style: AppTailwind.heading2),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Error:',
              style: AppTailwind.heading2,
            ),
            SizedBox(height: AppTailwind.spacing2),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(AppTailwind.spacing2),
              decoration: BoxDecoration(
                color: AppTailwind.backgroundDark.withOpacity(0.1),
                borderRadius: BorderRadius.circular(AppTailwind.radiusMd),
              ),
              child: Text(
                error.toString(),
                style: AppTailwind.bodySmall.copyWith(
                  fontFamily: 'monospace',
                ),
              ),
            ),
            SizedBox(height: AppTailwind.spacing3),
            Text(
              'Stack Trace:',
              style: AppTailwind.heading2,
            ),
            SizedBox(height: AppTailwind.spacing2),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(AppTailwind.spacing2),
              decoration: BoxDecoration(
                color: AppTailwind.backgroundDark.withOpacity(0.1),
                borderRadius: BorderRadius.circular(AppTailwind.radiusMd),
              ),
              child: Text(
                stackTrace.toString(),
                style: AppTailwind.bodySmall.copyWith(
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

// Global error handler for API errors
class ApiErrorHandler {
  static void handleError(Object error, StackTrace stackTrace) {
    // Log the error
    debugPrint('API Error: $error');
    debugPrint('Stack Trace: $stackTrace');
    
    // You can also send errors to a logging service here
    // For example: Crashlytics.recordError(error, stackTrace);
  }

  static String getErrorMessage(Object error) {
    if (error is Exception) {
      final message = error.toString();
      
      if (message.contains('server error') || message.contains('500')) {
        return 'Server error occurred. Please try again later.';
      } else if (message.contains('connection') || message.contains('network')) {
        return 'Network error. Please check your internet connection.';
      } else if (message.contains('timeout')) {
        return 'Request timed out. Please try again.';
      } else if (message.contains('404')) {
        return 'Resource not found.';
      } else if (message.contains('401')) {
        return 'Authentication required. Please log in.';
      } else if (message.contains('403')) {
        return 'Access denied. You don\'t have permission.';
      } else if (message.contains('Exception:')) {
        return message.replaceFirst('Exception: ', '');
      }
    }
    return 'An unexpected error occurred.';
  }
}
